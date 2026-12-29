import 'dart:async';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/pos/presentation/models/pos_line.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_invoice_pane.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_invoice_panel.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إجراءات سطر الفاتورة — من النقرة إلى أثرها.
///
/// «القائمة تُفتح ولا يحدث شيء» عطلٌ لا يُرى في مراجعة الكود: الاستدعاء
/// مكتوبٌ في مكانه، والعطلُ إمّا في **منطقة النقر** (بندٌ يُرسَم خارجها يبدو
/// سليماً ولا يستجيب) وإمّا في **ما بعدها** (الإجراء يقع ولا يُظهر شيئاً).
/// فالاختبار هنا طبقتان: أنّ البند يستدعي إجراءه، وأنّ الإجراء يُظهر أثره
/// على الشاشة فعلاً.
const _medicine = Medicine(
  id: 'm1',
  brandName: 'Augmentin',
  brandNameArabic: 'أوغمنتين ١٠٠٠ ملغ',
  genericName: 'Amoxicillin',
  barcode: '6201111111',
  dosageForm: DosageForm.tablet,
  categoryId: 'c',
  manufacturerId: 'f1',
  manufacturerName: 'شركة',
  units: [
    MedicineUnit(
      unitId: 'u1',
      unitName: 'علبة',
      salePrice: 1000,
      isDefault: true,
    ),
  ],
);

/// يفتح قائمةَ السطر بالنقرة اليمنى وينقر بنداً بنصّه.
///
/// لا أيقونةَ «⋮» بعد اليوم: ثالثُ زرٍّ في ذيل كلّ سطر أُزيل، وأفعالُه هنا.
Future<void> _openLineMenu(WidgetTester tester) async {
  // زرُّ الحذف نقطةٌ داخل السطر مضمونةُ الوجود — والنقرةُ اليمنى عليه تصل
  // إلى السطر نفسِه، فزرُّ الحذف يلتقط النقرةَ اليسرى وحدها.
  await tester.tapAt(
    tester.getCenter(find.byIcon(Icons.delete_outline).first),
    buttons: kSecondaryButton,
  );
  await tester.pumpAndSettle();
}

Future<void> _pickFromMenu(WidgetTester tester, String label) async {
  await _openLineMenu(tester);
  expect(
    find.text(label),
    findsOneWidget,
    reason: 'البند «$label» لم يُرسَم في القائمة',
  );
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── الطبقة الأولى: البند يستدعي إجراءه ──────────────────────────────────

  group('قائمة السطر تستدعي إجراءاتها', () {
    Future<_Calls> pump(WidgetTester tester, {double width = 520}) async {
      final calls = _Calls();
      final line = PosLine(
        medicine: _medicine,
        unit: _medicine.units.first,
        price: 1000,
      );
      addTearDown(line.dispose);
      final discountCtrl = TextEditingController();
      addTearDown(discountCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SizedBox(
                width: width,
                height: 600,
                child: PosInvoicePanel(
                  lines: [line],
                  currencyCode: 'SYP',
                  submitting: false,
                  onQuantityChanged: (_, _) {},
                  onPriceChanged: (_, _) {},
                  onStep: (_, _) {},
                  onRemove: (_) => calls.removed++,
                  onLineDiscount: (_) => calls.discounted++,
                  onPickBatch: (_) => calls.batchPicked++,
                  invoiceDiscount: 0,
                  discountController: discountCtrl,
                  onInvoiceDiscountChanged: (_) {},
                  paymentMethod: PaymentMethod.cash,
                  onPaymentMethodChanged: (_) {},
                  onSave: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return calls;
    }

    testWidgets('«اختيار الدفعة» يستدعي onPickBatch', (tester) async {
      final calls = await pump(tester);
      await _pickFromMenu(tester, 'اختيار الدفعة');
      expect(calls.batchPicked, 1);
    });

    testWidgets('«خصم على السطر» يستدعي onLineDiscount', (tester) async {
      final calls = await pump(tester);
      await _pickFromMenu(tester, 'خصم على السطر');
      expect(calls.discounted, 1);
    });

    testWidgets('«حذف» يستدعي onRemove', (tester) async {
      final calls = await pump(tester);
      await _pickFromMenu(tester, 'حذف');
      expect(calls.removed, 1);
    });

    testWidgets('زرّ الحذف المستقلّ يستدعي onRemove', (tester) async {
      final calls = await pump(tester);
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      expect(calls.removed, 1);
    });

    // الوضع المضغوط يُخفي زرّ الحذف المستقلّ — فيجب أن يبقى الحذف في القائمة،
    // وإلا اختفت الوظيفة كلّها في نافذةٍ مصغَّرة.
    testWidgets('في الوضع المضغوط يبقى زرُّ الحذف ظاهراً', (tester) async {
      final calls = await pump(tester, width: 360);
      // كان يختفي في المضغوط ويُترك لقائمة «⋮»؛ وقد ذهبت القائمةُ من الذيل.
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      expect(calls.removed, 1);
    });
  });

  // ── الطبقة الثانية: الإجراء يُظهر أثره على الشاشة ───────────────────────

  group('إجراءات السطر تُظهر أثرها', () {
    /// يبني لوحةَ فاتورةٍ حقيقية ويضع عليها سطراً، كما يفعل نقرُ كرتٍ.
    Future<GlobalKey<PosInvoicePaneState>> pump(WidgetTester tester) async {
      final key = GlobalKey<PosInvoicePaneState>();
      final notifier = ValueNotifier<Map<String, double>>(const {});
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currenciesProvider.overrideWith(
              (ref) async => const [
                Currency(
                  id: 'syp',
                  code: 'SYP',
                  name: 'ليرة',
                  symbol: 'ل.س',
                  exchangeRate: 1,
                  isBaseCurrency: true,
                  isActive: true,
                ),
              ],
            ),
            customersProvider.overrideWith((ref) async => const []),
            stockListProvider.overrideWith((ref) async => const []),
            dashboardProvider.overrideWith((ref) => Completer<Never>().future),
            // لا مستودع افتراضي: جلبُ الدفعات يقف عنده بهدوء — وهو عين
            // الحالة التي يشكو منها مَن «لا يحدث شيء» عنده.
            defaultWarehouseIdProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SizedBox(
                  width: 520,
                  height: 700,
                  child: PosInvoicePane(key: key, lineQuantities: notifier),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      key.currentState!.addMedicine(_medicine);
      await tester.pumpAndSettle();
      return key;
    }

    testWidgets('«خصم على السطر» يفتح حوار الخصم', (tester) async {
      await pump(tester);
      await _pickFromMenu(tester, 'خصم على السطر');
      expect(
        find.text('خصم السطر'),
        findsOneWidget,
        reason: 'حوار الخصم لم يُفتح بعد اختيار البند',
      );
    });

    testWidgets('«حذف» يُزيل السطر من الجدول', (tester) async {
      await pump(tester);
      expect(find.textContaining('أوغمنتين'), findsWidgets);
      await _pickFromMenu(tester, 'حذف');
      expect(find.text('انقر دواءً لإضافته'), findsOneWidget);
    });

    // بلا مستودعٍ افتراضي لا دفعات تُجلَب. المطلوب **قولُ العلّة بعينها**،
    // لا الصمت ولا رسالةٌ عامّة: الصمت يُقرأ «البند معطَّل» فيُضغَط مرّةً
    // بعد مرّة، و«لا توجد دفعات» تُرسل صاحبها يبحث في مخزونٍ سليم بينما
    // العطل في الإعدادات.
    //
    // بلا `pumpAndSettle` بعد النقر: الإشعار يعيش ٢٦٠٠ms ثمّ يُزيل نفسه،
    // والتسويةُ الكاملة تمرّ بعمره كلّه فلا يبقى منه ما يُفحَص — فيبدو
    // الاختبارُ كاشفاً عن صمتٍ وهو إنّما تأخّر عن النظر.
    testWidgets('«اختيار الدفعة» بلا مستودع يُعلن العلّة بعينها', (
      tester,
    ) async {
      await pump(tester);
      await _openLineMenu(tester);
      await tester.tap(find.text('اختيار الدفعة'));
      await tester.pump(); // تُغلَق القائمة ويبدأ الجلب
      await tester.pump(const Duration(milliseconds: 50)); // يعود بلا مستودع
      await tester.pump(const Duration(milliseconds: 300)); // يظهر الإشعار

      expect(
        find.textContaining('لم يُحدَّد المستودع'),
        findsOneWidget,
        reason: 'اختيار الدفعة بلا مستودع لم يُعلم المستخدم بالعلّة',
      );
      // يُستهلَك عمرُ الإشعار قبل نهاية الاختبار، وإلا بقي مؤقّتٌ معلّقاً.
      await tester.pumpAndSettle();
    });
  });
}

class _Calls {
  int removed = 0;
  int discounted = 0;
  int batchPicked = 0;
}
