import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/presentation/pages/subscription_page.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';

/// جوابُ الخادم كما هو (برو هدية)، تُبدَّل فيه حالةُ الباقة وحدها.
Map<String, dynamic> _json([
  Map<String, dynamic> current = const {},
  String code = 'pro',
]) {
  final json = jsonDecode(
    File('test/features/subscription/subscription_fixture.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  (json['current'] as Map<String, dynamic>).addAll({'code': code, ...current});
  for (final p in json['plans'] as List) {
    (p as Map)['isCurrent'] = p['code'] == code;
  }
  return json;
}

String _in(int days) =>
    DateTime.now().toUtc().add(Duration(days: days)).toIso8601String();

final _states = <String, Map<String, dynamic> Function()>{
  'هدية': _json,
  'أساسية': () => _json({
        'nameAr': 'الأساسية',
        'endsOn': null,
        'graceEndsOn': null,
        'isGift': false,
      }, 'basic'),
  'مهلة': () => _json({
        'status': 'past_due',
        'isGift': false,
        'endsOn': _in(-2),
        'graceEndsOn': _in(5),
      }),
  'منتهية': () => _json({
        'nameAr': 'الأساسية',
        'status': 'expired',
        'isGift': false,
        'endsOn': _in(-30),
        'graceEndsOn': _in(-23),
        'expiredPlanNameAr': 'البرو',
      }, 'basic'),
};

Future<void> _pump(
  WidgetTester tester,
  Size size,
  Future<MySubscription> Function() load, {
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        mySubscriptionProvider.overrideWith((ref) => load()),
        currentUserProvider
            .overrideWith((ref) async => {'pharmacyName': 'صيدلية النور'}),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: SubscriptionPage(),
        ),
      ),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  for (final size in const [Size(1920, 1080), Size(1366, 768), Size(800, 700)]) {
    for (final state in _states.entries) {
      testWidgets('بلا فيض: ${state.key} عند ${size.width.toInt()}',
          (tester) async {
        // ارتفاعٌ يبني القائمة كلَّها، فلا يختبئ فيضٌ تحت الطيّة.
        await _pump(tester, Size(size.width, 4000),
            () async => MySubscription.fromJson(state.value()));
        expect(tester.takeException(), isNull);
        expect(find.textContaining('المتقدّمة'), findsWidgets);
      });
    }
  }

  testWidgets('خادمٌ لا يعرف المسار بعد: رسالةٌ هادئة لا خطأ', (tester) async {
    await _pump(tester, const Size(390, 844),
        () async => throw const NotFoundFailure());
    expect(find.text(SubscriptionStrings.unavailable), findsOneWidget);
  });

  testWidgets('السنوي يبدّل السعر', (tester) async {
    await _pump(tester, const Size(1366, 4000),
        () async => MySubscription.fromJson(_json()));
    expect(find.textContaining('200'), findsWidgets);
    await tester.tap(find.textContaining(SubscriptionStrings.yearly).first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('000'), findsWidgets);
  });
}
