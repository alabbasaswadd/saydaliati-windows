#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {

// عنوان النافذة «صيدليتي» — يظهر في شريط المهام وAlt+Tab. مكتوبٌ بمحارف
// \u لا بالعربية مباشرةً: لا يتوقّف صوابُه على ترميز حفظ الملف ولا على
// خيار /utf-8 في المترجم.
constexpr const wchar_t kWindowTitle[] =
    L"\u0635\u064A\u062F\u0644\u064A\u062A\u064A";  // صيدليتي

// اسم القفل الذي يمنع تشغيل نسختين. `Local\` = جلسة المستخدم الحالي.
constexpr const wchar_t kSingleInstanceMutex[] =
    L"Local\\Saydaliati.SingleInstance";

// يُظهر نافذة النسخة العاملة ويأتي بها إلى الأمام.
void ActivateRunningInstance() {
  HWND existing =
      ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", kWindowTitle);
  if (existing == nullptr) return;
  if (::IsIconic(existing)) {
    ::ShowWindow(existing, SW_RESTORE);
  } else {
    ::ShowWindow(existing, SW_SHOW);
  }
  ::SetForegroundWindow(existing);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // **نسخةٌ واحدة فقط.** نقرتان على الأيقونة كانتا تفتحان نافذتين
  // تتشاركان قاعدة البيانات المحلية نفسها وطابور الفواتير غير المرسلة:
  // أخطاء «database is locked»، ومحاولتا إرسالٍ متزامنتان للعمليات
  // المعلّقة. والآن: النقرة الثانية تُظهر النافذة المفتوحة وتنتهي.
  HANDLE single_instance =
      ::CreateMutexW(nullptr, TRUE, kSingleInstanceMutex);
  if (single_instance != nullptr &&
      ::GetLastError() == ERROR_ALREADY_EXISTS) {
    ActivateRunningInstance();
    ::CloseHandle(single_instance);
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  // محرّك الرسم: Skia افتراضاً، لا Impeller.
  //
  // صار Impeller افتراضَ فلاتر على ويندوز، وهو يعتمد على Vulkan. وكروت
  // الرسوميات المدمجة القديمة (Intel HD وأمثالها بتعريفات لم تُحدَّث)
  // تُعلن دعمه ثم تفشل في العرض بصمت: نافذةٌ سوداء تماماً، بينما يبقى كل
  // شيءٍ آخر سليماً — التخطيط يعمل، والفأرة تعمل، والمؤشّر يتغيّر فوق
  // الحقول، ولا استثناء ولا رسالة. أسوأ أنواع الأعطال: لا شيء يدلّ عليه.
  //
  // وSkia هو ما عمل عليه التطبيق طوال عمره، والفارق في الأداء لا يُلحَظ في
  // تطبيق إدارةٍ كهذا — بينما الفارق في التوافق هو الفرق بين أن يعمل
  // البرنامج على جهاز الصيدلية أو لا يعمل أصلاً.
  //
  // ومَن أراد Impeller (جهازٌ حديث، أداءٌ أفضل) يضبط
  // SAYDALIATI_IMPELLER=1 — فالخيار محفوظ ولم يُغلَق.
  wchar_t impeller_env[8] = {0};
  const DWORD impeller_len = ::GetEnvironmentVariableW(
      L"SAYDALIATI_IMPELLER", impeller_env, 8);
  const bool want_impeller =
      impeller_len > 0 && impeller_env[0] == L'1';
  project.set_impeller_switch(want_impeller
                                  ? flutter::ImpellerSwitch::Enabled
                                  : flutter::ImpellerSwitch::Disabled);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  if (single_instance != nullptr) {
    ::ReleaseMutex(single_instance);
    ::CloseHandle(single_instance);
  }
  return EXIT_SUCCESS;
}
