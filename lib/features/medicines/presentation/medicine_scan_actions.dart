import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';

/// باركودٌ ممسوح في سياق بيعٍ أو شراءٍ أو جرد:
///  • دواءٌ من أدوية الصيدلية بهذا الباركود ← [onFound].
///  • وإلا ← إشعارٌ عابر يختفي وحده، **لا نافذة**.
///
/// كانت نافذة «الدواء غير موجود في مخزونك» تقفز مع كل علبةٍ غير مسجَّلة
/// وتوقف المسح حتى تُغلَق باليد — والماسح يُستعمل في لحظاتٍ متلاحقة لا
/// تحتمل ذلك. الإضافة من الكاتلوغ باقيةٌ في مكانها (زرّ الكاتلوغ وشاشته).
Future<void> handleScannedBarcode({
  required BuildContext context,
  required WidgetRef ref,
  required List<Medicine> catalog,
  required String code,
  required void Function(Medicine) onFound,
}) async {
  final match = catalog.findByBarcode(code);
  if (match != null) {
    onFound(match);
    return;
  }
  AppSnackbar.info(context, 'الباركود $code غير مسجَّل في أدويتك');
}
