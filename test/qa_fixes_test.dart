import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/app/shell/widgets/desktop_sidebar.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/permissions/current_user_permissions.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/session/stock_feature.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/core/update/app_update.dart';
import 'package:saydaliati/features/shortages/shortages.dart';
import 'package:saydaliati/features/shortages/shortages_page.dart';
import 'package:saydaliati/shared/widgets/cards/invoice_total_badge.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حرّاسُ إصلاحات تقرير ضمان الجودة — كلُّ اختبارٍ هنا يفشل إن عادت المشكلة.

const _cashier = CurrentUserPermissions(
  roleId: 'r',
  roleName: 'Cashier',
  codes: {'pos.use', 'sales.create'},
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── (1) تسجيل الخروج متاحٌ لمن لا يملك صلاحية الإعدادات ─────────────────
  testWidgets(
    'cashier without settings permission still sees «الحساب الشخصي»',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserPermissionsProvider.overrideWithValue(_cashier),
            effectiveOnlineProvider.overrideWithValue(true),
          // نوع الاشتراك يُقرأ من /Auth/me عبر الشبكة — يُعطى جاهزاً.
          stockFeatureEnabledProvider.overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Row(
                  children: [
                    const Spacer(),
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
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('الحساب الشخصي'), findsOneWidget);
      expect(find.text('الإعدادات'), findsNothing);
      // «تقرير AI» مخفيٌّ حتى يكتمل.
      expect(find.text('تقرير AI'), findsNothing);
    },
  );

  // ── (2) إجمالي الفاتورة مقروءٌ في الوضع الداكن ──────────────────────────
  testWidgets('invoice total uses the theme text colour, not black', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: InvoiceTotalBadge(total: 125000, selected: null, base: null),
        ),
      ),
    );
    final onSurface = AppTheme.dark.colorScheme.onSurface;
    final amount = tester.widget<Text>(find.text('125,000'));
    expect(amount.style?.color, onSurface);
    expect(amount.style?.color, isNot(Colors.black));
  });

  // ── (4) إخراج الأصناف من النواقص لمن يملك الصلاحية فقط ─────────────────
  Future<void> pumpShortages(
    WidgetTester tester,
    CurrentUserPermissions perms,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserPermissionsProvider.overrideWithValue(perms),
          shortagesProvider.overrideWith(
            (ref) async => [
              Shortage(
                id: 's1',
                medicineId: null,
                medicineName: 'بنادول',
                quantity: 3,
                note: '',
                createdOn: DateTime(2026, 12, 20),
                createdBy: 'أحمد',
              ),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: ShortagesPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cashier records shortages but cannot clear them', (
    tester,
  ) async {
    await pumpShortages(tester, _cashier);
    expect(find.byTooltip('إضافة نقص (اسم حرّ)'), findsOneWidget);
    expect(find.byTooltip('تأمّن — حذف من القائمة'), findsNothing);
    final doneAll = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.done_all),
        matching: find.byType(IconButton),
      ),
    );
    expect(doneAll.onPressed, isNull);
  });

  testWidgets('purchases.create holder can clear shortages', (tester) async {
    await pumpShortages(
      tester,
      const CurrentUserPermissions(
        roleId: 'r',
        roleName: 'Manager',
        codes: {'purchases.create'},
      ),
    );
    expect(find.byTooltip('تأمّن — حذف من القائمة'), findsOneWidget);
    final doneAll = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.done_all),
        matching: find.byType(IconButton),
      ),
    );
    expect(doneAll.onPressed, isNotNull);
  });

  // ── (5) اختيار التاريخ لا يصفّر الساعة ─────────────────────────────────
  group('withTimeOf', () {
    test('keeps the previous value\'s time on the new day', () {
      final r = withTimeOf(DateTime(2026, 3, 4), DateTime(2026, 1, 1, 14, 35));
      expect(r, DateTime(2026, 3, 4, 14, 35));
    });

    test('uses the current time when there is no previous value', () {
      final now = DateTime.now();
      final r = withTimeOf(DateTime(2025, 5, 5), null);
      expect(r.hour, now.hour);
      expect(r.minute, now.minute);
    });

    test('never puts today\'s time in the future', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final r = withTimeOf(today, DateTime(2020, 1, 1, 23, 59, 59));
      expect(r.isAfter(DateTime.now()), isFalse);
    });
  });

  // ── (11) التحديث لا يُنزَّل بلا بصمة أو عبر رابط غير مشفَّر ──────────────
  group('downloadInstaller refuses unsafe manifests', () {
    AppVersionInfo info({required String url, String sha = ''}) =>
        AppVersionInfo(
          versionCode: 99,
          versionName: '9.9.9',
          minVersionCode: 0,
          mandatory: false,
          installerUrl: url,
          notes: '',
          sha256: sha,
        );

    test('no sha256 → refused before any download', () async {
      await expectLater(
        downloadInstaller(
          info(url: 'https://example.com/Setup.exe'),
          onProgress: (_, _) {},
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('plain http → refused before any download', () async {
      await expectLater(
        downloadInstaller(
          info(url: 'http://example.com/Setup.exe', sha: 'a' * 64),
          onProgress: (_, _) {},
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
