import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/app/shell/widgets/desktop_sidebar.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/permissions/current_user_permissions.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/session/stock_feature.dart';
import 'package:saydaliati/core/theme/app_theme.dart';

/// لقطةٌ مرجعية للشريط الجانبيّ: لوحٌ أبيض، وسُلَّمُ خطٍّ متدرّج، وحدودٌ شعرة.
///
/// تُلتقط على خلفيةٍ بلون صفحة التطبيق كي يُرى الفرقُ بين اللوح والمحتوى —
/// وهو بيتُ القصيد من التغيير.
void main() {
  testWidgets('الشريط الجانبي — لوحٌ أبيض بخطٍّ متناسب', (tester) async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'));
    await cairo.load();
    try {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    } catch (_) {
      // غيابُ خطّ الأيقونات في حزمة الاختبار لا يُسقط اللقطة.
    }

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final theme = AppTheme.light;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // كلُّ الصلاحيات: اللقطةُ تُري الشريطَ كاملاً لا نصفَه.
          currentUserPermissionsProvider.overrideWithValue(
            const CurrentUserPermissions(
              roleId: 'r',
              roleName: 'Admin',
              codes: {},
              // مديرٌ كامل الصلاحيات: القائمةُ كلّها ظاهرة. كانت القائمة فارغةً
              // معلومةً (known) فتُخفي كلَّ مقيَّد بعد إصلاح «لا حجب قبل وصول
              // الصلاحيات» — فتفشل اللقطة على حالٍ لا تخصّ التصميم.
              known: false,
            ),
          ),
          // حالةُ الاتصال تُقرأ من تخزينٍ آمنٍ لا وجود له في الاختبار — تُعطى
          // هنا جاهزةً، فاللقطةُ عن الشكل لا عن الشبكة.
          effectiveOnlineProvider.overrideWithValue(true),
          // نوع الاشتراك يُقرأ من /Auth/me عبر الشبكة — يُعطى جاهزاً.
          stockFeatureEnabledProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: theme,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Row(
                children: [
                  // مساحةُ العمل بلونها، ليُقاس بياضُ اللوح عليها.
                  Expanded(
                    child: ColoredBox(color: theme.scaffoldBackgroundColor),
                  ),
                  DesktopSidebar(
                    currentIndex: 0,
                    currentLocation: '/',
                    expanded: true,
                    onToggle: () {},
                    onNavigate: (_) {},
                    onNavigateRoute: (_) {},
                    onOpenInNewTab: (_, _) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/desktop_sidebar.png'),
    );
    // رسمُ الخطوط يختلف بين الأنظمة — اللقطةُ مُولَّدةٌ على ويندوز.
  }, skip: !Platform.isWindows);
}
