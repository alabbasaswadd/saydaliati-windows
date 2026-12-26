import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/offline/sync/sync_service.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/auth/presentation/pages/account_page.dart';

/// الملف الشخصي على مقاسات نوافذ ويندوز الشائعة: بلا فيضٍ في العمودين، ولا
/// حين تضيق النافذة فيلتئمان عموداً واحداً.

class _FakeSync extends DataSyncController {
  @override
  SyncProgress build() =>
      SyncProgress(lastSyncedAt: DateTime(2026, 12, 24, 9, 40));
}

const _me = <String, dynamic>{
  'pharmacyName': 'صيدلية النور',
  'userName': 'أحمد الخطيب',
  'roleName': 'مدير',
  'phone': '+963 944 123 456',
  'email': 'very.long.pharmacy.email.address@example.com',
  'permissions': ['a', 'b', 'c', 'd', 'e'],
  'stockEnabled': true,
};

Future<void> _pump(
  WidgetTester tester,
  Size size,
  Map<String, dynamic> me, {
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) async => me),
        pendingOperationsCountProvider.overrideWith((ref) => Stream.value(2)),
        dataSyncControllerProvider.overrideWith(_FakeSync.new),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: AccountPage(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

void main() {
  for (final size in const [
    Size(1920, 1080),
    Size(1366, 768),
    Size(800, 700),
  ]) {
    testWidgets('بلا فيض عند ${size.width.toInt()}×${size.height.toInt()}', (
      tester,
    ) async {
      await _pump(tester, size, _me);
      expect(tester.takeException(), isNull);
      expect(find.text('أحمد الخطيب'), findsWidgets);
      expect(find.text('تسجيل الخروج'), findsWidgets);
    });
  }

  testWidgets('حساب الكاتلوغ فقط وحقول فارغة', (tester) async {
    await _pump(tester, const Size(1366, 768), const {
      'pharmacyName': '',
      'userName': '',
      'stockEnabled': false,
    });
    expect(tester.takeException(), isNull);
    expect(find.text('كاتلوغ فقط'), findsOneWidget);
  });

  // لقطة للمراجعة البصرية (لا تُقارَن): flutter test --update-goldens
  testWidgets('لقطة الملف الشخصي', (tester) async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'));
    await cairo.load();
    try {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    } catch (_) {}
    await _pump(tester, const Size(1366, 768), _me);
    await expectLater(
      find.byType(AccountPage),
      matchesGoldenFile('goldens/account_page.png'),
    );
  }, tags: ['golden']);
}
