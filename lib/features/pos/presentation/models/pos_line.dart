import 'package:flutter/widgets.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/sales/domain/entities/medicine_batch.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// سطر في فاتورة نقطة البيع.
///
/// نموذج عرضٍ لا نموذج مجال: يحمل متحكّمَي النصّ لخليّتي «الكمية»
/// و«الإفرادي» لأنّ الخليّتين تُحرَّران **داخل الجدول** لا في نافذة. وبقاء
/// المتحكّم مع السطر لا في الودجة يحفظ موضع المؤشّر وما كُتب جزئياً عبر
/// إعادات البناء وإعادة ترتيب الصفوف — ولو عاش في الودجة لانتقل نصّ السطر
/// المحذوف إلى السطر الذي ورث مكانه.
///
/// [dispose] واجبٌ على المالك عند حذف السطر أو التخلّص من الشاشة.
class PosLine {
  PosLine({required this.medicine, required this.unit, required double price})
      : quantity = 1,
        unitPrice = price,
        discount = 0,
        qtyController = TextEditingController(text: Formatters.qty(1)),
        priceController = TextEditingController(text: Formatters.editable(price));

  final Medicine medicine;
  final MedicineUnit unit;

  double quantity;
  double unitPrice;

  /// خصم على هذا السطر — **مبلغ** بعملة الفاتورة لا نسبة، كما في شاشة
  /// المبيعات: الصيدلي يحسم «٥٠٠ ليرة» لا «٣٪»، والنسبة تُجبره على حسابٍ
  /// ذهنيّ عند كل سطر.
  double discount;

  /// دفعات هذا الدواء المتاحة في المستودع، وأقربُها انتهاءً أولاً.
  ///
  /// تُجلَب بعد إضافة السطر لا قبلها: الإضافة نقرةٌ واحدة يجب أن تُرى فوراً،
  /// وانتظارُ الشبكة قبل ظهور السطر يجعل الصندوق يبدو عالقاً.
  List<MedicineBatch> batches = const [];

  /// الدفعة المختارة — افتراضها أقربُ انتهاءً (FEFO)، ويغيّرها المستخدم.
  ///
  /// `null` تعني «اترك الاختيار للخادم»: هو يطبّق FEFO نفسه، فغيابُ الاختيار
  /// ليس عطلاً بل تفويضاً.
  MedicineBatch? selectedBatch;

  final TextEditingController qtyController;
  final TextEditingController priceController;

  double get total => quantity * unitPrice - discount;

  /// الإجمالي قبل الخصم — يُعرَض مشطوباً حين يكون ثمّة خصم.
  double get grossTotal => quantity * unitPrice;

  /// يكتب القيم في المتحكّمين — بعد تغيير جاء من غير لوحة المفاتيح (زرّا
  /// −/+ أو إعادة تسعيرٍ عند تبديل العملة).
  void syncQuantityText() => qtyController.text = Formatters.editable(quantity);

  void syncPriceText() => priceController.text = Formatters.editable(unitPrice);

  void dispose() {
    qtyController.dispose();
    priceController.dispose();
  }
}
