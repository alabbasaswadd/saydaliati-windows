import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/pages/windows_locked_page.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/features/subscription/windows_access.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  bool locked(PlanAccess plan) {
    final container = ProviderContainer(
        overrides: [planAccessProvider.overrideWithValue(plan)]);
    addTearDown(container.dispose);
    return container.read(windowsLockedProvider);
  }

  test('يُقفل بمنعٍ صريح وعلى ويندوز وحده', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(locked(const PlanAccess({PlanKeys.windows: false})), isTrue);
    expect(locked(const PlanAccess({PlanKeys.windows: true})), isFalse);
    expect(locked(const PlanAccess({'export.files': true})), isFalse);
    expect(locked(PlanAccess.unknown), isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(locked(const PlanAccess({PlanKeys.windows: false})), isFalse);
  });

  testWidgets('شاشةُ القفل تسمّي الباقة، وتعيد السؤال فتنفتح', (tester) async {
    final json = jsonDecode(
        File('test/features/subscription/subscription_fixture.json')
            .readAsStringSync()) as Map<String, dynamic>;
    for (final p in json['plans'] as List) {
      (p as Map)['isCurrent'] = p['code'] == 'basic';
    }
    var on = false;
    late WidgetRef probe;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) async => {
              'features': {PlanKeys.windows: on}
            }),
        mySubscriptionProvider
            .overrideWith((ref) async => MySubscription.fromJson(json)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Consumer(builder: (_, ref, _) {
            probe = ref;
            ref.watch(windowsLockedProvider);
            return const WindowsLockedPage();
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(SubscriptionStrings.featureTitle(PlanKeys.windows)),
        findsOneWidget);
    expect(find.text(SubscriptionStrings.unlockedBy('البرو')), findsOneWidget);
    expect(probe.read(windowsLockedProvider), isTrue);

    await tester.tap(find.text(SubscriptionStrings.recheck));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(SubscriptionStrings.stillLocked), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    on = true;
    await tester.tap(find.text(SubscriptionStrings.recheck));
    await tester.pumpAndSettle();
    expect(probe.read(windowsLockedProvider), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
