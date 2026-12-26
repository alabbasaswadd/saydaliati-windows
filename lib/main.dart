import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nativeapi/nativeapi.dart' show DisplayManager;
import 'package:saydaliati/app/app.dart';
import 'package:saydaliati/app/di/app_bootstrap.dart';
import 'package:saydaliati/app/shell/app_window.dart';
import 'package:saydaliati/core/config/app_version.dart';
import 'package:saydaliati/core/diagnostics/startup_log.dart';
import 'package:window_manager/window_manager.dart';

/// نقطة البدء.
///
/// كل مرحلةٍ تُسجَّل في [StartupLog]: نافذةٌ سوداء على جهاز عميلٍ بعيد لا تقول
/// أين وقف التطبيق، والسجلّ يقولها في سطر. وكل خطأٍ غير ملتقَط — في الإقلاع أو
/// في أيّ إطارٍ بعده — يُكتب فيه أيضاً بدل أن يذهب إلى العدم.
void main() async {
  // الإصدار الفعلي لا رقمٌ مكتوب: كان '1.2.0+15' ثابتاً والتطبيق 1.4.1،
  // فسجلُّ تشخيصٍ من جهاز عميل يكذب في أوّل سطر.
  StartupLog.begin(kAppVersion);

  // أخطاء الإطار (build/layout/paint) — تصل هنا بدل أن تُطبع في العدم.
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    StartupLog.error(details.exception, details.stack);
    previousOnError?.call(details);
  };

  // أخطاء غير متزامنة خارج الإطار (مستقبلات معلّقة، قنوات منصّة…).
  PlatformDispatcher.instance.onError = (error, stack) {
    StartupLog.error(error, stack);
    return false;
  };

  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    StartupLog.write('تهيئة فلاتر: تمّت');

    // window_manager 0.6: واجهةٌ أصلية متزامنة (nativeapi) — لا
    // `ensureInitialized` ولا `waitUntilReadyToShow`: تُضبط الخصائص ثم
    // `show()`. و[appWindow] لا شيء على الويب أو إن تعذّرت المكتبة الأصلية.
    final window = appWindow;
    if (window != null) {
      StartupLog.write('تهيئة مدير النوافذ: تمّت');

      // المقاس يتبع الشاشة لا رقماً ثابتاً.
      //
      // كان الحدّ الأدنى 1280×720 **منطقياً**، وهو أكبر من شاشة لابتوب
      // 1366×768 عند تكبير 125% (المتاح حينها 1092×614 فقط) — فتُطلَب نافذةٌ
      // لا تتّسع لها الشاشة. ولا رسالة تُنبّه، بل نافذةٌ تتصرّف تصرّفاً غير
      // محدَّد. والمقاس الآن يُقصّ إلى ما تسمح به الشاشة فعلاً، ويبقى
      // الافتراضيّ المريح حين تتّسع.
      // مساحة العمل (الشاشة ناقص شريط المهام) — ما كان `visibleSize` في
      // screen_retriever، بالوحدات نفسها التي تُضبط بها النافذة.
      final display = DisplayManager.instance.getPrimary();
      final screen =
          display?.workArea.toRect().size ?? const Size(1366, 768);
      StartupLog.write('الشاشة: ${screen.width.toInt()}×${screen.height.toInt()}'
          ' | التكبير: ${display?.scaleFactor ?? 1}');

      // هامشٌ بسيط فلا تلتصق النافذة بالحافة.
      final width = math.min(1366.0, screen.width - 40);
      final height = math.min(768.0, screen.height - 60);

      // مخرجُ نجاةٍ من شريط العنوان المخصَّص.
      //
      // إخفاء إطار النظام (`TitleBarStyle.hidden`) يجعل النافذة تُدار بإطارٍ
      // من صنعنا. وعلى بعض أجهزة ويندوز 10 يُرسَم الإطار ولا يُعرَض —
      // فتبقى النافذة سوداء بلا خطأٍ ولا استثناء، وهو أسوأ أنواع الأعطال:
      // لا شيء يدلّ عليه.
      //
      // فمتى وُجد المتغيّر `SAYDALIATI_NATIVE_TITLEBAR` عاد إطار النظام
      // المعتاد. التطبيق يصير بشريطَي عنوان — شكلٌ أقلّ أناقة، لكنه **يُرى**،
      // وهذا وحده يفصل العطل عن غيره ويُعطي المستخدم مخرجاً فورياً بدل
      // انتظار بناءٍ جديد.
      final nativeTitleBar =
          Platform.environment['SAYDALIATI_NATIVE_TITLEBAR'] != null;
      StartupLog.write('شريط العنوان: ${nativeTitleBar ? "نظام" : "مخصَّص"}'
          ' | محرّك الرسم: '
          '${Platform.environment['SAYDALIATI_IMPELLER'] == '1' ? "Impeller" : "Skia"}');

      window.titleBarStyle =
          nativeTitleBar ? TitleBarStyle.normal : TitleBarStyle.hidden;
      // أزرار النظام (تصغير/تكبير/إغلاق) مخفيّةٌ مع الشريط المخصَّص: التطبيق
      // يرسم أزراره في [WindowControls]. منذ 0.6 يسري هذا الإعداد على ويندوز
      // أيضاً وقيمته الافتراضية «ظاهرة» — فبدونه تظهر مجموعتا أزرار.
      window.isWindowControlButtonsVisible = nativeTitleBar;
      window.setSize(Size(width, height).toNative(), false);
      // الأدنى لا يتجاوز المتاح أبداً.
      window.minimumSize =
          Size(math.min(1024.0, width), math.min(640.0, height)).toNative();
      window.isVisibleInTaskbar = true;
      window.center();
      StartupLog.write('المقاس المطلوب: ${width.toInt()}×${height.toInt()}');

      window.show();
      window.focus();

      final bounds = window.bounds.toRect();
      StartupLog.write('إظهار النافذة: تمّ — الفعليّ:'
          ' ${bounds.width.toInt()}×${bounds.height.toInt()}'
          ' عند (${bounds.left.toInt()},${bounds.top.toInt()})');
    }

    // أوّل إطارٍ مرسوم: وجودُ هذا السطر يفصل «لا يرسم» عن «يرسم ولا يُرى».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      StartupLog.write('أوّل إطار: رُسم');
    });

    StartupLog.write('تشغيل التطبيق…');
    runApp(AppBootstrap.wrap(const SaydaliatiApp()));
  }, (error, stack) {
    StartupLog.error(error, stack);
  });
}
