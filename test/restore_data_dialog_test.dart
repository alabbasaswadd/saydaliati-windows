import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/sync/restore_controller.dart';
import 'package:saydaliati/core/sync/restore_service.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/features/settings/presentation/widgets/restore_data_dialog.dart';

/// متحكّمٌ لا يلمس قاعدةً ولا شبكة: يُسجّل ما طُلبت إعادةُ تخزينه.
class _FakeRestore extends RestoreController {
  _FakeRestore(this._initial);

  final RestoreProgress _initial;
  final List<String> requested = [];

  @override
  RestoreProgress build() => _initial;

  @override
  Future<void> restoreMany(List<String> types) async => requested.addAll(types);
}

void main() {
  Future<_FakeRestore> pumpSheet(
    WidgetTester tester, {
    RestoreProgress progress = const RestoreProgress(),
  }) async {
    final fake = _FakeRestore(progress);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [restoreControllerProvider.overrideWith(() => fake)],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: RestoreDataSheet()),
          ),
        ),
      ),
    );
    await tester.pump();
    return fake;
  }

  testWidgets(
    'تُعرض الأنواعُ كلُّها بأسمائها، وآخرُ إعادةِ تخزينٍ لكلٍّ منها',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpSheet(
        tester,
        progress: RestoreProgress(
          lastRestoredAt: {
            SyncEntityTypes.medicines: DateTime(2026, 12, 23, 9, 5),
          },
        ),
      );

      for (final label in [
        AppStrings.syncCurrencies,
        AppStrings.syncUnits,
        AppStrings.syncCategories,
        AppStrings.restoreMyMedicines,
        AppStrings.syncStock,
        AppStrings.syncCustomers,
        AppStrings.restoreAccounts,
        AppStrings.restoreCatalog,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      // ختمٌ محفوظ يُعرض بوقته، وما لا ختمَ له يقول ذلك صراحةً.
      expect(find.textContaining('09:05'), findsOneWidget);
      expect(find.text(AppStrings.neverRestored), findsNWidgets(7));
    },
  );

  testWidgets('زرُّ الصفّ يُعيد تخزين نوعه وحده', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fake = await pumpSheet(tester);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, AppStrings.syncCurrencies),
        matching: find.byIcon(Icons.refresh),
      ),
    );
    await tester.pump();

    expect(fake.requested, [SyncEntityTypes.currencies]);
  });

  testWidgets('«إعادة تخزين الكل» تمرّ بالأنواع بالترتيب المعلن', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fake = await pumpSheet(tester);

    await tester.tap(find.text(AppStrings.restoreAll));
    await tester.pump();

    expect(fake.requested, SyncEntityTypes.restorable);
  });

  testWidgets('أثناء سحبةٍ جارية: دوّارةٌ على الجاري، وانتظارٌ على المطبور، '
      'و«الكل» معطّل', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpSheet(
      tester,
      progress: const RestoreProgress(
        running: SyncEntityTypes.medicines,
        queued: [SyncEntityTypes.stocks],
      ),
    );

    expect(find.text(AppStrings.restoring), findsOneWidget);
    expect(find.text(AppStrings.restoreQueued), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    final all = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, AppStrings.restoreAll),
    );
    expect(all.onPressed, isNull);
  });

  testWidgets('تعذّرٌ يُقال في مكان وقتِ الإعادة، لا يُبتلع', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpSheet(
      tester,
      progress: const RestoreProgress(
        results: {
          SyncEntityTypes.customers: RestoreResult.serverEmpty,
          SyncEntityTypes.stocks: RestoreResult.offline,
        },
      ),
    );

    expect(find.text(AppStrings.restoreServerEmpty), findsOneWidget);
    expect(find.text(AppStrings.restoreOffline), findsOneWidget);
  });
}
