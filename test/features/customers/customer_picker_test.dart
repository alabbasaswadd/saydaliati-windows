import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/customers/domain/entities/customer.dart';
import 'package:saydaliati/features/customers/domain/repositories/customer_repository.dart';
import 'package:saydaliati/features/customers/presentation/widgets/customer_picker_field.dart';
import 'package:saydaliati/features/shortcuts/shortcut_providers.dart';

class _FakeCustomers implements CustomerRepository {
  final rows = <Customer>[];

  @override
  Future<Result<List<Customer>>> getCustomers() async =>
      Result.success([...rows]);

  @override
  Future<Result<Customer>> create({
    required String firstName,
    String lastName = '',
    String phone = '',
    String address = '',
  }) async {
    final created = Customer(
        id: 'new',
        firstName: firstName,
        lastName: lastName,
        phone: phone,
        address: address);
    // القائمةُ لا تتحدّث: الاختيارُ يعتمد على المُعاد لا على البحث فيها.
    return Result.success(created);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('«عميل جديد» من الفاتورة يفتح النموذج ويحفظ ويختار العميل',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeCustomers();
    Customer? picked;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        customerRepositoryProvider.overrideWithValue(repo),
        shortcutBindingsProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(builder: (_, setState) => Consumer(builder: (_, ref, _) {
            final list = ref.watch(customersProvider).value ?? const [];
            return SizedBox(
              width: 220,
              child: CustomerPickerField(
                compact: true,
                customers: list,
                selectedId: picked?.id,
                onSelected: (c) => setState(() => picked = c),
              ),
            );
          })),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CustomerPickerField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عميل جديد'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'أحمد');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(picked?.firstName, 'أحمد');
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('أحمد'), findsOneWidget);
  });
}
