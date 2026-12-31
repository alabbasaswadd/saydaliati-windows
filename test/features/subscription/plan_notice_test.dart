import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/network/dio_error_mapper.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/pages/subscription_page.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// زرٌّ تحكمه الباقة يبقى ظاهراً دائماً؛ والباقةُ تقرّر: الفعلُ أم التنويه.

MySubscription _subscription(String code) {
  final json = jsonDecode(
    File('test/features/subscription/subscription_fixture.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final p in json['plans'] as List) {
    (p as Map)['isCurrent'] = p['code'] == code;
  }
  return MySubscription.fromJson(json);
}

const _basic = <String, dynamic>{
  'export.files': false,
  'accounts.max': 1,
  'ai.ask.weekly': 0,
  'reports.archive.months': 12,
};

Future<void> _pump(
  WidgetTester tester, {
  required Widget child,
  Map<String, dynamic>? features = _basic,
  String code = 'basic',
  bool dark = false,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWith((ref) async => {'features': features}),
      mySubscriptionProvider.overrideWith((ref) async => _subscription(code)),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark : AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        // يُراقَب كما في التطبيق، فتصل القيمُ قبل أوّل ضغطة.
        child: Consumer(builder: (_, ref, _) {
          ref.watch(planAccessProvider);
          return Scaffold(body: Center(child: child));
        }),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('القيمُ كما يرسلها الخادم', () {
    const access = PlanAccess(
        {'on': true, 'off': false, 'ten': 10, 'zero': 0, 'unlimited': null});
    expect(access.allows('on'), isTrue);
    expect(access.allows('off'), isFalse);
    expect(access.allows('ten'), isTrue);
    expect(access.allows('zero'), isFalse);
    expect(access.allows('unlimited'), isTrue);
    expect(access.allows('missing'), isFalse);
    expect(access.limit('ten'), 10);
    expect(access.limit('unlimited'), isNull);
    // قيمةٌ من غير نوعها لا تُسقط الشاشة.
    expect(access.limit('on'), isNull);
    // خادمٌ لا يرسل القيم: لا يُقفل شيء.
    expect(PlanAccess.unknown.allows('off'), isTrue);
  });

  test('المنعُ الصريح وحده يُقفل ما كان للجميع', () {
    const key = PlanKeys.netPrices;
    expect(const PlanAccess({key: false}).denies(key), isTrue);
    expect(const PlanAccess({key: true}).denies(key), isFalse);
    // خادمٌ أقدم من الميزة، ثمّ اشتراكٌ انقضى، ثمّ قيمٌ لم تصل.
    expect(const PlanAccess({'export.files': true}).denies(key), isFalse);
    expect(const PlanAccess({}).denies(key), isTrue);
    expect(PlanAccess.unknown.denies(key), isFalse);
  });

  test('شكلا الرفض كما يرسلهما الخادم يُقرآن حدَّ باقة', () {
    for (final (status, body) in [
      (422, {
        'message': 'خطأ في البيانات المدخلة.',
        'errors': {
          'Entitlement': ['حدّ']
        },
      }),
      (403, {
        'Succeeded': false,
        'Data': null,
        'Errors': {
          'Entitlement': ['حدّ']
        },
      }),
    ]) {
      expect(planRefusalOf(DioErrorMapper.fromResponse(status, body)), 'حدّ');
    }
  });

  Widget export(VoidCallback done) => Builder(
        builder: (context) => TextButton(
          onPressed: () {
            if (planAllows(context, PlanKeys.export)) done();
          },
          child: const Text('تصدير'),
        ),
      );

  testWidgets('الأساسية: تنويهٌ يسمّي الباقة ويفتح الباقات', (tester) async {
    var exported = false;
    await _pump(tester, child: export(() => exported = true));
    await tester.tap(find.text('تصدير'));
    await tester.pumpAndSettle();

    expect(exported, isFalse);
    expect(find.text(SubscriptionStrings.featureTitle(PlanKeys.export)),
        findsOneWidget);
    expect(find.text(SubscriptionStrings.unlockedBy('البرو')), findsOneWidget);

    await tester.tap(find.text(SubscriptionStrings.seePlans));
    await tester.pumpAndSettle();
    expect(find.byType(SubscriptionPage), findsOneWidget);
  });

  testWidgets('البرو: الفعلُ يُنفَّذ بلا تنويه', (tester) async {
    var exported = false;
    await _pump(tester,
        features: const {'export.files': true},
        code: 'pro',
        child: export(() => exported = true));
    await tester.tap(find.text('تصدير'));
    await tester.pumpAndSettle();
    expect(exported, isTrue);
    expect(find.byType(PlanNotice), findsNothing);
  });

  testWidgets('حدُّ الحسابات يُنبَّه إليه قبل فتح النموذج', (tester) async {
    bool? room;
    await _pump(tester,
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () => room = planHasRoomForUser(context, 1),
            child: const Text('مستخدم'),
          ),
        ));
    await tester.tap(find.text('مستخدم'));
    await tester.pumpAndSettle();
    expect(room, isFalse);
    expect(find.text(SubscriptionStrings.accountsFull(1)), findsOneWidget);
  });

  const refusal = BusinessFailure(code: 'Entitlement', message: 'حدُّ الأرشيف');

  testWidgets('ميزةٌ أُضيفت بعد نشر التطبيق: اسمُها وباقتُها من الخادم',
      (tester) async {
    final json = jsonDecode(
      File('test/features/subscription/subscription_fixture.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final p in (json['plans'] as List).cast<Map<String, dynamic>>()) {
      p['isCurrent'] = p['code'] == 'basic';
      (p['features'] as List).add({
        'key': 'new.feature',
        'nameAr': 'ميزة جديدة',
        'included': p['code'] != 'basic',
      });
    }
    final error = DioErrorMapper.fromResponse(422, {
      'errors': {
        'Entitlement': ['غير متاحة في باقتك'],
        'EntitlementFeature': ['new.feature'],
      },
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        mySubscriptionProvider
            .overrideWith((ref) async => MySubscription.fromJson(json)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: ErrorState.fromError(error)),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('ميزة جديدة'), findsOneWidget);
    expect(find.text('غير متاحة في باقتك'), findsOneWidget);
    expect(find.text(SubscriptionStrings.unlockedBy('البرو')), findsOneWidget);
  });

  testWidgets('رفضُ الخادم لحدٍّ في الباقة تنويهٌ لا عطل', (tester) async {
    await _pump(tester, child: ErrorState.fromError(refusal, onRetry: () {}));
    expect(find.byType(PlanNoticeView), findsOneWidget);
    expect(find.text('حدُّ الأرشيف'), findsOneWidget);

    await _pump(tester,
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFailureSnackbar(context, refusal),
            child: const Text('حفظ'),
          ),
        ));
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('حدُّ الأرشيف'), findsOneWidget);
  });
}
