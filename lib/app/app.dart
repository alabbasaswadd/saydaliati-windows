import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/router/app_router.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/constants/app_constants.dart';
import 'package:saydaliati/core/localization/app_material_localizations.dart';
import 'package:saydaliati/core/refresh/auto_refresh_service.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/core/session/session_state.dart';
import 'package:saydaliati/core/sync/live_sync_controller.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/catalog/net_price_unlock.dart';
import 'package:saydaliati/features/settings/presentation/providers/appearance_provider.dart';
import 'package:saydaliati/features/subscription/windows_access.dart';

/// The root widget. Applies the app theme and forces Arabic / RTL app-wide via
/// the Arabic locale + Material localizations (which set `TextDirection.rtl` for
/// the whole widget tree — no manual `Directionality` needed).
class SaydaliatiApp extends ConsumerStatefulWidget {
  const SaydaliatiApp({super.key});

  @override
  ConsumerState<SaydaliatiApp> createState() => _SaydaliatiAppState();
}

class _SaydaliatiAppState extends ConsumerState<SaydaliatiApp> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // نافذةٌ عاد إليها المستخدم بعد أن تركها: ما جرى على الجهاز الآخر في
    // غيابه لم يصل إعلانُه إن كانت القناة قد انقطعت. فتُفتَح إن كانت مغلقة
    // ويُسأل الخادمُ سؤالاً واحداً صغيراً — ولا يكلّف شيئاً حين لا جديد.
    //
    // ولا تُغلَق القناة عند الذهاب إلى الخلفية كما في الهاتف: نافذةٌ مصغّرة
    // على سطح المكتب تبقى في الواجهة عملياً، وإغلاقُ القناة عندها يُفقد
    // التحديثَ الفوريّ في أكثر أوقات اليوم استعمالاً.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(liveSyncControllerProvider.notifier).resume(),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);

    // Instantiate the offline sync orchestrator so it pushes queued writes and
    // re-pulls catalogs on startup and whenever connectivity returns (keepAlive
    // keeps it running for the whole session).
    ref.watch(dataSyncControllerProvider);

    // التحديث التلقائي كل 5 دقائق للبيانات المالية والإدارية.
    ref.watch(autoRefreshServiceProvider);

    // المزامنة الحيّة: تفتح قناة الإعلانات ما دام التطبيق مفتوحاً، وتسحب فرقَ
    // ما تغيّر عند الفتح وعند عودة الاتصال — فيظهر بيعُ الموبايل على ويندوز
    // (والعكس) بلا انتظارِ دورةٍ ولا ضغطِ زرّ.
    ref.watch(liveSyncControllerProvider);
    ref.watch(netPriceUnlockProvider);

    // دخولٌ والبرنامجُ مقفل لا يسحب شيئاً؛ فحين تفتحه الترقيةُ تُسحب البيانات.
    ref.listen(windowsLockedProvider, (wasLocked, locked) {
      if (wasLocked != true || locked) return;
      if (ref.read(sessionControllerProvider).value is! Authenticated) return;
      unawaited(ref.read(dataSyncControllerProvider.notifier).syncAll());
    });

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        // قبل المندوب الأصلي: الشهر رقمٌ في كل منتقيات التاريخ (11 لا نوفمبر).
        AppMaterialLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
