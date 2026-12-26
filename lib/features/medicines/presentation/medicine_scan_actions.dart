import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/catalog/catalog_barcode_lookup.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';

/// باركودٌ ممسوح في سياق بيعٍ أو شراءٍ أو جرد:
///  • دواءٌ من أدوية الصيدلية بهذا الباركود ← [onFound].
///  • وإلا، إن قبل الداعي أصناف الكاتلوغ ([onCatalogItem]) ← يُبحث في
///    الكاتلوغ العام، فإن وُجد الصنف سُلِّم إليه.
///  • وإلا ← إشعارٌ عابر يختفي وحده، **لا نافذة**.
///
/// كانت نافذة «الدواء غير موجود في مخزونك» تقفز مع كل علبةٍ غير مسجَّلة
/// وتوقف المسح حتى تُغلَق باليد — والماسح يُستعمل في لحظاتٍ متلاحقة لا
/// تحتمل ذلك.
Future<void> handleScannedBarcode({
  required BuildContext context,
  required WidgetRef ref,
  required List<Medicine> catalog,
  required String code,
  required void Function(Medicine) onFound,
  Future<void> Function(CatalogItem item, String scannedCode)? onCatalogItem,
}) async {
  final match = catalog.findByBarcode(code);
  if (match != null) {
    onFound(match);
    return;
  }
  if (onCatalogItem != null) {
    final item = await catalogItemByBarcode(ref, code);
    if (!context.mounted) return;
    if (item != null) {
      await onCatalogItem(item, code);
      return;
    }
    AppSnackbar.warning(
        context, 'الباركود $code غير موجود في أدويتك ولا في الكاتلوغ');
    return;
  }
  AppSnackbar.warning(context, 'الباركود $code غير مسجَّل في أدويتك');
}
