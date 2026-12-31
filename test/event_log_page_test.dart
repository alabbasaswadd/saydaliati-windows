import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/event_log/event_log.dart';
import 'package:saydaliati/features/event_log/presentation/event_details_dialog.dart';
import 'package:saydaliati/features/event_log/presentation/event_log_page.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/users/user_providers.dart';

Map<String, dynamic> _event(String id, String action, String title) => {
      'id': id,
      'occurredOn': DateTime(2026, 12, 30, 12).toUtc().toIso8601String(),
      'userName': 'أحمد',
      'action': action,
      'summary': 'أحمد: $title',
      'changesCount': 1,
    };

class _FakeApi implements ApiClient {
  final List<Map<String, dynamic>> calls = [];

  @override
  Future<dynamic> get(String path,
      {Map<String, dynamic>? queryParameters}) async {
    if (path.endsWith('/e1')) {
      return {
        ..._event('e1', 'update', 'تعديل دواء Panadol'),
        'changes': [
          {
            'action': 'update',
            'entityName': 'دواء',
            'targetName': 'Panadol',
            'fields': [
              {'label': 'السعر', 'oldValue': '1200.00', 'newValue': '1500.50'},
            ],
          },
        ],
      };
    }
    // التنويهُ يجلب الباقات بنفسه؛ والمعدودُ طلباتُ السجل وحدها.
    if (!path.endsWith('/EventLog')) return const <dynamic>[];
    calls.add(queryParameters ?? const {});
    final page = queryParameters?['page'] as int;
    return {
      'items': [
        _event('e$page', 'update', 'تعديل دواء رقم $page'),
        _event('d$page', 'delete', 'حذف عميل رقم $page'),
      ],
      'hasMore': page == 1,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, _FakeApi api,
    {PlanAccess plan = PlanAccess.unknown}) async {
  tester.view.physicalSize = const Size(1366, 768);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      effectiveOnlineProvider.overrideWithValue(true),
      planAccessProvider.overrideWithValue(plan),
      staffUsersProvider.overrideWith((ref) async => const []),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: EventLogPage(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('الجدولُ يعرض مَن فعل ماذا ومتى', (tester) async {
    await _pump(tester, _FakeApi());
    expect(find.text('تعديل دواء رقم 1'), findsOneWidget);
    expect(find.text('حذف عميل رقم 1'), findsOneWidget);
    expect(find.text('أحمد'), findsNWidgets(2));
    expect(find.text('2026-12-30 12:00'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('الأقدمُ صفحةٌ تالية، والفلترُ يعيد إلى الأولى', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    await tester.tap(find.text(AppStrings.eventOlder));
    await tester.pumpAndSettle();
    expect(api.calls.last['page'], 2);
    expect(find.text('تعديل دواء رقم 2'), findsOneWidget);

    // «حذف» في المبدّل أعلى الصفحة، لا في عمود العملية.
    await tester.tap(
        find.descendant(of: find.byType(AppBar), matching: find.text('حذف')));
    await tester.pumpAndSettle();
    expect(api.calls.last['page'], 1);
    expect(api.calls.last['action'], 'delete');
  });

  testWidgets('النقرُ المزدوج يفتح القيمَ قبل وبعد', (tester) async {
    await _pump(tester, _FakeApi());
    final row = find.text('تعديل دواء رقم 1');
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(EventChangesView), findsOneWidget);
    expect(find.text('قبل: 1,200'), findsOneWidget);
    expect(find.text('بعد: 1,500.5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('خارجَ الباقة: تنويهٌ بلا طلب', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api,
        plan: const PlanAccess({PlanKeys.eventLog: false}));
    expect(find.byType(PlanNoticeView), findsOneWidget);
    expect(api.calls, isEmpty);
  });

  test('القيمُ الخام تُقرأ كما يفهمها المستخدم', () {
    expect(eventValueText(null), '—');
    expect(eventValueText('false'), 'لا');
    expect(eventValueText('120.00'), '120');
    expect(eventValueText('2026-12-31T00:00:00.0000000Z'), '2026-12-31');
  });
}
