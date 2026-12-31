import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/presentation/plan_welcome.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_welcome_dialog.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

MySubscription _data(String? welcomeId, {String code = 'pro'}) {
  final json = jsonDecode(
      File('test/features/subscription/subscription_fixture.json')
          .readAsStringSync()) as Map<String, dynamic>;
  final plans = json['plans'] as List;
  for (final p in plans) {
    (p as Map)['isCurrent'] = p['code'] == code;
    for (final f in p['features'] as List) {
      (f as Map)['descriptionAr'] =
          'شرح مبسط يقول للصيدلي ماذا تفعل ميزة ${f['nameAr']} في يومه وكيف تفيده.';
    }
  }
  final plan = plans.firstWhere((p) => (p as Map)['code'] == code) as Map;
  (json['current'] as Map<String, dynamic>).addAll({
    'code': code,
    'nameAr': plan['nameAr'],
    'welcomeId': welcomeId,
    'features': plan['features'],
  });
  return MySubscription.fromJson(json);
}

/// خادمٌ وهمي: قيمُ الباقة ومعرّفُ التفعيل يتبدّلان بين فتحٍ وفتح.
class _Server {
  Map<String, dynamic>? features = {'client.windows': true};
  String? welcomeId = 'a1';
  bool online = true;
  int calls = 0;
}

late WidgetRef _ref;

Future<void> _open(WidgetTester tester, _Server server,
    {bool Function()? canInterrupt}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(ProviderScope(
    // كما في المزوّد الحقيقي: لا إعادةَ محاولةٍ تلقائية.
    retry: (_, _) => null,
    overrides: [
      currentUserProvider.overrideWith(
          (ref) async => {'userId': 'u1', 'features': server.features}),
      mySubscriptionProvider.overrideWith((ref) async {
        server.calls++;
        if (!server.online) throw Exception('بلا اتصال');
        return _data(server.welcomeId);
      }),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Consumer(builder: (context, ref, _) {
          _ref = ref;
          listenPlanWelcome(context, ref,
              canInterrupt: canInterrupt ?? () => true);
          return Scaffold(
            body: TextButton(
              onPressed: () => maybeShowPlanWelcome(context, ref),
              child: const Text('فتح'),
            ),
          );
        }),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester) async {
  await tester.tap(find.text('فتح'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final dialog = find.byType(PlanWelcomeDialog);

  testWidgets('تُعرض مرّةً بعد التفعيل، وتعود لتفعيلٍ جديد وحده', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _start(tester);
    expect(dialog, findsOneWidget);
    await tester.tap(find.text(SubscriptionStrings.welcomeSkip));
    await tester.pumpAndSettle();

    await _open(tester, server);
    await _start(tester);
    expect(dialog, findsNothing);
    expect(server.calls, 1, reason: 'لا نداءَ ما دامت الباقةُ على حالها');

    // تغيّرت القيمُ والتفعيلُ نفسُه: سؤالٌ بلا نافذة.
    server.features = {'client.windows': true, 'accounts.max': 5};
    await _open(tester, server);
    await _start(tester);
    expect((server.calls, dialog.evaluate().length), (2, 0));

    server
      ..features = {'ai.inventory': true}
      ..welcomeId = 'b2';
    await _open(tester, server);
    await _start(tester);
    expect(dialog, findsOneWidget);
    await tester.tap(find.text(SubscriptionStrings.welcomeSkip));
    await tester.pumpAndSettle();
  });

  testWidgets('الانقطاعُ يُعاد، وخادمٌ أقدم لا يعرض شيئاً', (tester) async {
    final server = _Server()..online = false;
    await _open(tester, server);
    await _start(tester);
    expect(dialog, findsNothing);

    server.online = true;
    await _open(tester, server);
    await _start(tester);
    expect(dialog, findsOneWidget);
    await tester.tap(find.text(SubscriptionStrings.welcomeSkip));
    await tester.pumpAndSettle();

    SharedPreferences.setMockInitialValues({});
    server.welcomeId = null;
    await _open(tester, server);
    await _start(tester);
    expect(dialog, findsNothing);
  });

  testWidgets('تفعيلٌ والتطبيقُ مفتوح: تظهر، إلّا أثناء البيع', (tester) async {
    for (final selling in [true, false]) {
      final server = _Server()..features = {'client.windows': false};
      await _open(tester, server, canInterrupt: () => !selling);
      server.features = {'client.windows': true};
      _ref.invalidate(currentUserProvider);
      await tester.pumpAndSettle();
      expect(dialog, selling ? findsNothing : findsOneWidget);
    }
  });

  for (final (name, size, code) in [
    ('phone', const Size(360, 640), 'pro'),
    ('desktop', const Size(1280, 800), 'advanced'),
  ]) {
    testWidgets('كلُّ مزايا الباقة مشروحة بلا فيض: $name', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final data = _data('a1', code: code);
      bool? result;
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // فوق الملاحة: النافذةُ تأخذ الاتجاهَ كما في التطبيق.
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showPlanWelcome(context, data),
            child: const Text('فتح'),
          ),
        ),
      ));
      await _start(tester);
      expect(find.text(SubscriptionStrings.welcomeTitle(data.current.name)),
          findsOneWidget);

      final seen = <String>{};
      void collect() => seen.addAll(tester
          .widgetList<Text>(find.descendant(
              of: dialog, matching: find.byType(Text, skipOffstage: false)))
          .map((t) => t.data ?? ''));
      Future<void> readPage(String button) async {
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        collect();
        await tester.drag(find.byType(ListView).last, const Offset(0, -400));
        await tester.pumpAndSettle();
        collect();
      }

      await readPage(SubscriptionStrings.welcomeStart);
      while (find.text(SubscriptionStrings.welcomeNext).evaluate().isNotEmpty) {
        await readPage(SubscriptionStrings.welcomeNext);
      }
      for (final f in data.current.features) {
        expect(seen.contains(f.name), f.included, reason: f.name);
      }
      await tester.tap(find.text(SubscriptionStrings.welcomeDone));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  }
}
