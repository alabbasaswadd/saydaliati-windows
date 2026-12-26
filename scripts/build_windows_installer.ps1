<#
  build_windows_installer.ps1
  One-shot: build the Flutter Windows Release and package it into
  dist\Setup.exe with Inno Setup. Run on a Windows machine from any directory.

  Prerequisites (Windows only):
    - Flutter SDK (Dart >= 3.13), with `flutter config --enable-windows-desktop`
    - Visual Studio 2022+ with the "Desktop development with C++" workload
    - Inno Setup 6  (https://jrsoftware.org/isdl.php)

  Usage:
    powershell -ExecutionPolicy Bypass -File scripts\build_windows_installer.ps1
    powershell -ExecutionPolicy Bypass -File scripts\build_windows_installer.ps1 -Portable
    powershell -ExecutionPolicy Bypass -File scripts\build_windows_installer.ps1 -Dev

  -Portable also produces dist\Saydaliati-<version>-portable.zip: the Release
  folder with the three C++ runtime DLLs copied in beside the exe, for machines
  where an admin installer cannot be run.

  -Dev points the build at the dev API server instead of production, and
  packages it as dist\Setup-dev.exe with its own app name/install folder/
  AppId ("صيدليتي (ديف)") so it installs side-by-side with a production
  install on the same machine instead of overwriting it.
#>

param(
    [switch]$Portable,
    [switch]$Dev
)

# Dev builds point at the dev API server instead of the production default
# baked into AppConfig.apiBaseUrl (lib\core\config\app_config.dart).
$DevApiBaseUrl = 'http://169.58.139.217:5010'

# Auto-update channel: where Setup.exe + latest.json are uploaded on the site.
# The app reads <base>/latest.json at startup (lib\core\update\app_update.dart).
$ProdUpdateBase = 'https://builds.codetechsyria.com/saydaliati_windows_prod'
$DevUpdateBase  = 'https://builds.codetechsyria.com/saydaliati_windows_dev'
$UpdateBase = if ($Dev) { $DevUpdateBase } else { $ProdUpdateBase }

$ErrorActionPreference = 'Stop'

# Project root = parent of this script's folder.
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
Write-Host "==> Project: $root"

# ---------------------------------------------------------------------------
#  Version: pubspec.yaml is the single source. It is written into
#  lib\core\config\app_version.dart (what the app compares against
#  latest.json) and into the installer version, so the three never drift.
# ---------------------------------------------------------------------------
$pubVersion = (Select-String -Path (Join-Path $root 'pubspec.yaml') -Pattern '^version:\s*(\S+)').Matches[0].Groups[1].Value.Trim()
if ($pubVersion -notmatch '^(\d+\.\d+\.\d+)\+(\d+)$') {
    throw "pubspec version '$pubVersion' must look like 1.2.3+45"
}
$versionName = $Matches[1]
$buildNumber = [int]$Matches[2]
Write-Host "==> Version $versionName (build $buildNumber)"

$versionFile = Join-Path $root 'lib\core\config\app_version.dart'
# ASCII only: Windows PowerShell 5.1 reads this BOM-less script as ANSI, so
# any Arabic in the generated text would be written back as mojibake.
$versionDart = @"
// GENERATED from pubspec.yaml by scripts/build_windows_installer.ps1.
// Do not edit by hand; test/app_version_test.dart fails if it drifts.

/// Displayed version ($versionName).
const String kAppVersionName = '$versionName';

/// Build number - increases with every release; versions compare by it.
const int kAppBuildNumber = $buildNumber;

/// Full version as in pubspec ($pubVersion).
const String kAppVersion = '`$kAppVersionName+`$kAppBuildNumber';
"@
[System.IO.File]::WriteAllText($versionFile, $versionDart, (New-Object System.Text.UTF8Encoding($false)))

# ---------------------------------------------------------------------------
#  Visual C++ runtime
#
#  A Flutter Windows app is built with MSVC and links dynamically against
#  VCRUNTIME140.dll, VCRUNTIME140_1.dll and MSVCP140.dll. Windows does NOT ship
#  them: on a clean machine the app dies at startup with
#  "VCRUNTIME140_1.dll was not found" before painting anything.
#
#  So the installer carries Microsoft's own redistributable installer. It is
#  taken from the local Visual Studio installation when present (first-party,
#  no network), and otherwise downloaded from Microsoft's official permalink.
#  Either way its Authenticode signature is verified before use — a runtime
#  installer runs elevated on every customer machine, so an unverified binary
#  is not an option.
# ---------------------------------------------------------------------------
$redistDir = Join-Path $root 'build\redist'
$redistExe = Join-Path $redistDir 'vc_redist.x64.exe'
$redistUrl = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'

# Visual Studio install roots - used for both the redist installer and, with
# -Portable, the app-local runtime DLLs. Defined once at top level so the
# portable step does not depend on which branch staged the redist.
$vsRoots = @(
    "$env:ProgramFiles\Microsoft Visual Studio",
    "${env:ProgramFiles(x86)}\Microsoft Visual Studio"
) | Where-Object { Test-Path $_ }

function Assert-MicrosoftSigned([string]$path) {
    $sig = Get-AuthenticodeSignature -FilePath $path
    if ($sig.Status -ne 'Valid') {
        throw "Signature check failed for $path (status: $($sig.Status))."
    }
    if ($sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        throw "Unexpected signer for $path : $($sig.SignerCertificate.Subject)"
    }
    Write-Host "    signature: Valid, Microsoft Corporation"
}

# ---------------------------------------------------------------------------
#  Authenticode code signing (saydaliati.exe + Setup.exe)
#
#  Unsigned, Windows shows "Unknown publisher" / SmartScreen on every install
#  and every auto-update, and nothing proves the installer came from us.
#  A certificate is bought from a CA (OV or EV code-signing); point the script
#  at it with ONE of:
#    SAYDALIATI_SIGN_PFX      = path to the .pfx   (+ SAYDALIATI_SIGN_PASSWORD)
#    SAYDALIATI_SIGN_THUMBPRINT = SHA1 thumbprint of a cert in the user store
#  Optional: SAYDALIATI_SIGN_TIMESTAMP (default DigiCert RFC-3161 server).
#  Without them the build still succeeds, with a loud warning.
# ---------------------------------------------------------------------------
$signPfx = $env:SAYDALIATI_SIGN_PFX
$signThumb = $env:SAYDALIATI_SIGN_THUMBPRINT
$signTimestamp = if ($env:SAYDALIATI_SIGN_TIMESTAMP) { $env:SAYDALIATI_SIGN_TIMESTAMP } else { 'http://timestamp.digicert.com' }
$canSign = [bool]($signPfx -or $signThumb)

function Find-SignTool {
    $cmd = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $kits = "${env:ProgramFiles(x86)}\Windows Kits\10\bin"
    if (Test-Path $kits) {
        $found = Get-ChildItem $kits -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match '\\x64\\' } |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    return $null
}

function Invoke-CodeSign([string]$path) {
    if (-not $canSign) {
        Write-Warning "NOT SIGNED: $path - set SAYDALIATI_SIGN_PFX or SAYDALIATI_SIGN_THUMBPRINT. Users will see 'Unknown publisher'."
        return
    }
    $signtool = Find-SignTool
    if (-not $signtool) { throw "signtool.exe not found - install the Windows 10/11 SDK (Signing Tools)." }
    $signArgs = @('sign', '/fd', 'SHA256', '/tr', $signTimestamp, '/td', 'SHA256')
    if ($signPfx) {
        $signArgs += @('/f', $signPfx)
        if ($env:SAYDALIATI_SIGN_PASSWORD) { $signArgs += @('/p', $env:SAYDALIATI_SIGN_PASSWORD) }
    }
    else {
        $signArgs += @('/sha1', $signThumb)
    }
    & $signtool @signArgs $path
    if ($LASTEXITCODE -ne 0) { throw "signtool failed for $path (exit $LASTEXITCODE)" }
    $sig = Get-AuthenticodeSignature -FilePath $path
    if ($sig.Status -ne 'Valid') { throw "Signature not valid after signing $path ($($sig.Status))" }
    Write-Host "    signed: $path  [$($sig.SignerCertificate.Subject)]"
}

Write-Host "==> Visual C++ redistributable"
if (-not (Test-Path $redistDir)) { New-Item -ItemType Directory -Force $redistDir | Out-Null }

if (Test-Path $redistExe) {
    Write-Host "    already staged: $redistExe"
    Assert-MicrosoftSigned $redistExe
}
else {
    # Newest vc_redist.x64.exe shipped with any local Visual Studio install.
    $local = $null
    foreach ($vs in $vsRoots) {
        $found = Get-ChildItem -Path $vs -Recurse -Filter 'vc_redist.x64.exe' -ErrorAction SilentlyContinue |
                 Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($found) { $local = $found; break }
    }

    if ($local) {
        Write-Host "    copying from Visual Studio: $($local.FullName)"
        Copy-Item $local.FullName $redistExe -Force
    }
    else {
        Write-Host "    not found locally - downloading from $redistUrl"
        Invoke-WebRequest -Uri $redistUrl -OutFile $redistExe -UseBasicParsing
    }
    Assert-MicrosoftSigned $redistExe
}

Write-Host "==> flutter pub get"
flutter pub get

Write-Host "==> build_runner codegen (freezed / json_serializable / riverpod / drift)"
dart run build_runner build --delete-conflicting-outputs

if ($Dev) {
    Write-Host "==> flutter build windows --release (DEV -> $DevApiBaseUrl)"
    flutter build windows --release --dart-define=API_BASE_URL=$DevApiBaseUrl --dart-define=UPDATE_MANIFEST_URL=$DevUpdateBase/latest.json
}
else {
    Write-Host "==> flutter build windows --release"
    flutter build windows --release
}

$releaseDir = Join-Path $root 'build\windows\x64\runner\Release'
if (-not (Test-Path (Join-Path $releaseDir 'saydaliati.exe'))) {
    throw "Release build not found at $releaseDir - did `flutter build windows` succeed?"
}

# The app exe is signed BEFORE Inno packs it, so the installed file carries
# the signature too (not only the installer wrapper).
Write-Host "==> Code signing: saydaliati.exe"
Invoke-CodeSign (Join-Path $releaseDir 'saydaliati.exe')

# Locate ISCC.exe (Inno Setup compiler) - machine-wide or per-user install.
$iscc = $null
foreach ($p in @(
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles(x86)}\Inno Setup 7\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 7\ISCC.exe",
        "$env:LOCALAPPDATA\Programs\Inno Setup 7\ISCC.exe")) {
    if ($p -and (Test-Path $p)) { $iscc = $p; break }
}
if (-not $iscc) {
    $cmd = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if ($cmd) { $iscc = $cmd.Source }
}
if (-not $iscc) {
    throw "ISCC.exe (Inno Setup 6) not found. Install it from https://jrsoftware.org/isdl.php"
}
Write-Host "==> Inno Setup: $iscc"

if ($Dev) {
    & $iscc "/DDEV=1" "/DMyAppVersion=$versionName" "windows\installer\saydaliati.iss"
}
else {
    & $iscc "/DMyAppVersion=$versionName" "windows\installer\saydaliati.iss"
}
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed with exit code $LASTEXITCODE" }

$setupName = if ($Dev) { 'Setup-dev.exe' } else { 'Setup.exe' }
$setup = Join-Path $root "dist\$setupName"

# Signed BEFORE hashing: latest.json's sha256 must describe the final bytes.
Write-Host "==> Code signing: $setupName"
Invoke-CodeSign $setup
Write-Host ""
Write-Host "==> Done. Installer at: $setup"
Get-Item $setup | Format-List Name, Length, LastWriteTime

# ---------------------------------------------------------------------------
#  latest.json - the auto-update manifest. Upload it together with the
#  installer to $UpdateBase/ ; every installed app compares its build number
#  with versionCode at startup and offers the update. sha256 lets the app
#  refuse a corrupted or tampered download before running it as admin.
#
#  minVersionCode / mandatory: raise them by hand (in this file, after the
#  build) only when older builds must stop working - e.g. a breaking API change.
# ---------------------------------------------------------------------------
$hash = (Get-FileHash -Path $setup -Algorithm SHA256).Hash.ToLower()
$manifest = [ordered]@{
    versionCode    = $buildNumber
    versionName    = $versionName
    minVersionCode = 0
    mandatory      = $false
    installerUrl   = "$UpdateBase/$setupName"
    sha256         = $hash
    notes          = ''
}
$manifestPath = Join-Path $root 'dist\latest.json'
[System.IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
Write-Host "==> Update manifest: $manifestPath  (upload with $setupName to $UpdateBase/)"

# ---------------------------------------------------------------------------
#  Portable package (optional)
#
#  Same Release folder plus app-local copies of the three runtime DLLs the exe
#  imports. Windows searches the executable's own directory first, so the app
#  runs without the machine-wide redistributable and without admin rights.
#
#  App-local deployment is supported by Microsoft, with one trade-off worth
#  knowing: these copies are NOT serviced by Windows Update, so a security fix
#  to the C++ runtime reaches the installer flow but not this zip. The
#  installer remains the recommended channel.
# ---------------------------------------------------------------------------
if ($Portable) {
    Write-Host ""
    Write-Host "==> Portable package"

    $crtDir = Get-ChildItem -Path $vsRoots -Recurse -Directory -Filter 'Microsoft.VC*.CRT' -ErrorAction SilentlyContinue |
              Where-Object { $_.FullName -match '\\x64\\' -and $_.FullName -notmatch 'onecore|debug' } |
              Sort-Object FullName -Descending | Select-Object -First 1
    if (-not $crtDir) {
        throw "Visual C++ redist DLL folder (Microsoft.VC14x.CRT\x64) not found - install the VS C++ workload."
    }
    Write-Host "    runtime DLLs from: $($crtDir.FullName)"

    # Exactly what the exe imports (msvcp140 itself pulls only the two vcruntime
    # DLLs), so nothing unnecessary ships.
    $needed = @('vcruntime140.dll', 'vcruntime140_1.dll', 'msvcp140.dll')

    $stage = Join-Path $root 'build\portable\Saydaliati'
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    New-Item -ItemType Directory -Force $stage | Out-Null
    Copy-Item (Join-Path $releaseDir '*') $stage -Recurse -Force

    foreach ($dll in $needed) {
        $src = Join-Path $crtDir.FullName $dll
        if (-not (Test-Path $src)) { throw "Missing $dll in $($crtDir.FullName)" }
        Assert-MicrosoftSigned $src
        Copy-Item $src $stage -Force
    }

    $version = (Select-String -Path (Join-Path $root 'pubspec.yaml') -Pattern '^version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
    $zip = Join-Path $root "dist\Saydaliati-$version-portable.zip"
    if (Test-Path $zip) { Remove-Item $zip -Force }
    Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal

    Write-Host "==> Portable zip: $zip"
    Get-Item $zip | Format-List Name, Length, LastWriteTime
}
