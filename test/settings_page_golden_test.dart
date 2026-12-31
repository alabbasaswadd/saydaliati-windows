import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/offline/sync/sync_service.dart';
import 'package:saydaliati/core/sync/restore_controller.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/core/update/app_update.dart';
import 'package:saydaliati/features/settings/presentation/pages/settings_page.dart';
import 'package:saydaliati/features/settings/presentation/providers/appearance_provider.dart';
import 'package:saydaliati/features/settings/sale_stock_settings.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/warehouses/domain/entities/warehouse.dart';

/// لقطةٌ مرجعية لشاشة الإعدادات بعد إعادة تصميمها لسطح المكتب: خمسُ مجموعاتٍ
/// في عمودين، وصفوفٌ بأيقونةٍ مصبوغةٍ وشرحٍ تحت الاسم.
///
/// تُلتقط بعرض 1366 — أشيعُ عرض شاشةٍ عند الزبائن — فيُرى توازنُ العمودين على
/// ما يُرى عليه فعلاً، لا على عرضٍ مثاليّ لا يحدث.

// ── مزوّدات مُستبدَلة: اللقطةُ عن الشكل لا عن الشبكة ───────────────────────

class _FakeWorkMode extends WorkModeController {
  @override
  WorkMode build() => WorkMode.auto;
}

class _FakeSync extends DataSyncController {
  @override
  SyncProgress build() =>
      SyncProgress(lastSyncedAt: DateTime(2026, 12, 24, 9, 40));
}

class _FakeRestore extends RestoreController {
  @override
  RestoreProgress build() => const RestoreProgress();
}

class _FakeUpdate extends AppUpdateController {
  @override
  UpdateState build() => const UpdateState();
}

class _FakeThemeMode extends ThemeModeController {
  @override
  ThemeMode build() => ThemeMode.system;
}

void main() {
  testWidgets('الإعدادات — عمودان على سطح المكتب', (tester) async {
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

    tester.view.physicalSize = const Size(1366, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pharmacyNameProvider.overrideWith((ref) => 'صيدلية النور'),
          defaultWarehouseProvider.overrideWith(
            (ref) => const Warehouse(id: 'w1', name: 'المستودع الرئيسي'),
          ),
          allowNegativeSaleProvider.overrideWith((ref) => false),
          lowStockThresholdProvider.overrideWith((ref) async => 10),
          assistantSalesAlertsProvider.overrideWith((ref) async => true),
          planAccessProvider.overrideWithValue(PlanAccess.unknown),
          pendingOperationsCountProvider.overrideWith((ref) => Stream.value(3)),
          workModeControllerProvider.overrideWith(_FakeWorkMode.new),
          dataSyncControllerProvider.overrideWith(_FakeSync.new),
          restoreControllerProvider.overrideWith(_FakeRestore.new),
          appUpdateProvider.overrideWith(_FakeUpdate.new),
          themeModeProvider.overrideWith(_FakeThemeMode.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: SettingsPage(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // مكانُه الشريط الجانبي وحده، يراه مَن لا صلاحية له على الإعدادات.
    expect(find.text('الملفّ الشخصي'), findsNothing);

    await expectLater(
      find.byType(SettingsPage),
      matchesGoldenFile('goldens/settings_page.png'),
    );
  });
}
