import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';

/// الصنف صاحبُ هذا الباركود في الكاتلوغ العام — المرآة المحلية أولاً، ثم
/// الخادم.
///
/// الخادم يُسأل حين لا تعرف المرآة، لا حين تفرغ فقط: جهازٌ نزّل الكاتلوغ قبل
/// شهر لا يحمل الصنف الذي نزل هذا الأسبوع، والصيدلي يقرأ باركوده عن العلبة.
///
/// لا يرمي أبداً: مسحةٌ لا تصل الشبكة تسقط إلى «غير موجود»، لا أن تُفجّر
/// الشاشة في منتصف فاتورة.
Future<CatalogItem?> catalogItemByBarcode(WidgetRef ref, String code) async {
  final needle = code.trim();
  if (needle.isEmpty) return null;
  try {
    final local =
        await ref.read(catalogLocalDataSourceProvider).byBarcode(needle);
    if (local != null) return local;
  } catch (_) {
    // مرآةٌ معطوبة أو قاعدة مقفلة — الخادم ما يزال جواباً.
  }
  try {
    return await ref.read(catalogRemoteDataSourceProvider).byBarcode(needle);
  } catch (_) {
    return null;
  }
}
