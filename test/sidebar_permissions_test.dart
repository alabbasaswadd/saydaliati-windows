import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/app/shell/widgets/desktop_sidebar.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/permissions/current_user_permissions.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/session/stock_feature.dart';
import 'package:saydaliati/core/theme/app_theme.dart';

Future<void> _pump(WidgetTester tester, Set<String> codes) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserPermissionsProvider.overrideWithValue(
          CurrentUserPermissions(
              roleId: 'r', roleName: 'Cashier', codes: codes, known: true),
        ),
        effectiveOnlineProvider.overrideWithValue(true),
        stockFeatureEnabledProvider.overrideWithValue(true),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: DesktopSidebar(
              currentIndex: 0,
              currentLocation: '/',
              expanded: true,
              onToggle: () {},
              onNavigate: (_) {},
              onNavigateRoute: (_) {},
              onOpenInNewTab: (_, _) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('غير المدير: الحساب الشخصي ظاهر والإعدادات مخفيّة',
      (tester) async {
    await _pump(tester, {PermissionCodes.posUse});
    expect(find.text('الحساب الشخصي'), findsOneWidget);
    expect(find.text('الإعدادات'), findsNothing);
  });

  testWidgets('صاحب صلاحية الإعدادات يراهما معاً', (tester) async {
    await _pump(tester, {PermissionCodes.settingsManage});
    expect(find.text('الحساب الشخصي'), findsOneWidget);
    expect(find.text('الإعدادات'), findsOneWidget);
  });

  testWidgets('فواتير التسوية في قسم الفواتير والمرتجعات', (tester) async {
    await _pump(tester, {
      PermissionCodes.reportsView,
      PermissionCodes.salesReturn,
      PermissionCodes.medicinesView,
    });
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('فواتير التسوية'), greaterThan(y('الفواتير والمرتجعات')));
    expect(y('فواتير التسوية'), lessThan(y('الأدوية وتوابعها')));
  });

  testWidgets('سجل الأحداث لمن يرى المستخدمين فقط', (tester) async {
    await _pump(tester, {PermissionCodes.posUse});
    expect(find.text('سجل الأحداث'), findsNothing);
  });

  testWidgets('صاحب صلاحية المستخدمين يرى سجل الأحداث', (tester) async {
    await _pump(tester, {PermissionCodes.usersView});
    expect(find.text('سجل الأحداث'), findsOneWidget);
  });
}
