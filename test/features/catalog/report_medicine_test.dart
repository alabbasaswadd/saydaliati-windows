import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/exceptions.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/report_medicine_dialog.dart';

class _MockApi extends Mock implements ApiClient {}

void main() {
  late _MockApi api;

  setUp(() {
    api = _MockApi();
    when(() => api.post(any(), data: any(named: 'data')))
        .thenAnswer((_) async => {'sent': true});
  });

  Future<void> open(
      WidgetTester tester, void Function(BuildContext) onTap) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => onTap(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> sent() => verify(() => api.post(
        ApiEndpoints.catalogReportIssue,
        data: captureAny(named: 'data'),
      )).captured.single as Map<String, dynamic>;

  Future<void> send(WidgetTester tester) async {
    await tester.tap(find.text(AppStrings.reportSend));
    await tester.pumpAndSettle();
  }

  testWidgets('a wrong value: pick what is wrong, then it is sent and thanked',
      (tester) async {
    await open(
      tester,
      (c) => showReportMedicineIssue(c,
          name: 'بانادول', barcode: '621', catalogItemId: 'cat-1'),
    );

    // Nothing picked yet: there is nothing to send.
    await send(tester);
    verifyNever(() => api.post(any(), data: any(named: 'data')));

    await tester.tap(find.text('سعر النت'));
    await tester.tap(find.text('الباركود'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, '1.7 دولار');
    await tester.tap(find.text(AppStrings.reportSend));
    // The toast is one animation that ends by removing itself, so settling
    // would run past it.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    expect(sent(), {
      'issues': ['net_price', 'barcode'],
      'catalogItemId': 'cat-1',
      'medicineName': 'بانادول',
      'barcode': '621',
      'correctValue': '1.7 دولار',
      'note': '',
      'source': 'برنامج ويندوز',
    });
    expect(find.text(AppStrings.reportSent), findsOneWidget);
    expect(find.text(AppStrings.reportSend), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('a missing medicine starts from what was searched',
      (tester) async {
    await open(tester, (c) => showReportMissingMedicine(c, ' دواء جديد '));
    await send(tester);
    final data = sent();
    expect(data['issues'], ['missing']);
    expect(data['medicineName'], 'دواء جديد');
    expect(data['barcode'], '');
  });

  testWidgets('a scanned number lands in the barcode field', (tester) async {
    await open(tester, (c) => showReportMissingMedicine(c, '6211234567890'));
    await send(tester);
    final data = sent();
    expect(data['barcode'], '6211234567890');
    expect(data['medicineName'], '');
  });

  testWidgets('a failed report keeps the dialog and says why', (tester) async {
    when(() => api.post(any(), data: any(named: 'data'))).thenThrow(
        const ServerException(message: 'تعذّر إرسال البلاغ الآن', statusCode: 422));
    await open(tester, (c) => showReportMissingMedicine(c, 'دواء'));
    await send(tester);

    expect(find.text('تعذّر إرسال البلاغ الآن'), findsOneWidget);
    expect(find.text('دواء'), findsOneWidget);
    expect(find.text(AppStrings.reportSent), findsNothing);
  });
}
