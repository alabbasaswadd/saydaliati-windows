import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/config/app_version.dart';

void main() {
  test('app_version.dart matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match =
        RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(kAppVersion, match!.group(1),
        reason: 'شغّل سكربت البناء أو حدّث lib/core/config/app_version.dart');
  });
}
