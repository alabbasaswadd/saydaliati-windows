import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

/// نافذة التطبيق الأصلية — مدخلٌ واحد لـ`window_manager` في كل البرنامج.
///
/// منذ 0.6 صار `window_manager` واجهةً أصلية عبر FFI (مكتبة `nativeapi`) لا
/// قناةَ منصّة: النداء يُحمِّل مكتبةً أصلية فوراً. فيُعاد `null` على الويب،
/// وفي اختبارات الواجهة (لا نافذة أصلية فيها)، وإن تعذّر تحميلها لأيّ سبب —
/// فتمضي الشاشات بلا تحكّمٍ بالنافذة بدل أن تنهار.
Window? get appWindow {
  if (kIsWeb || !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
    return null;
  }
  if (_cached != null) return _cached;
  try {
    return _cached = WindowManager.instance.getCurrent();
  } catch (_) {
    return null;
  }
}

Window? _cached;

/// يُسجّل مستمعاً لأحداث النافذة ويُرجع دالّة إلغائه (لا شيء إن لم توجد نافذة).
VoidCallback listenToAppWindow(void Function(WindowEvent event) onEvent) {
  final window = appWindow;
  if (window == null) return () {};
  try {
    final id = window.addListener(onEvent);
    return () {
      try {
        window.removeListener(id);
      } catch (_) {}
    };
  } catch (_) {
    return () {};
  }
}
