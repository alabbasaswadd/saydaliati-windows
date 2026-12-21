import 'package:saydaliati/features/catalog/catalog_providers.dart'
    show nameManufacturerKeys;
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';

/// بديلٌ واحد ومقابلُه في «أدويتي» إن وُجد.
class AlternativeEntry {
  const AlternativeEntry({required this.alternative, this.owned});

  /// كما أعاده الخادم — من الكاتلوغ الوطني.
  final Medicine alternative;

  /// دواء الصيدلية المطابق، أو `null` إن لم يكن عندها.
  final Medicine? owned;

  bool get isOwned => owned != null;
}

/// يقسم البدائل حسب امتلاك الصيدلية لها — كما في الموبايل.
///
/// القسمة هنا لا على الخادم: `Medicine/{id}/alternatives` يبحث في الكاتلوغ
/// الوطني بالمادة الفعّالة ولا يعرف ما تملكه هذه الصيدلية. والمطابقة بالقاعدة
/// نفسها التي ترسم ✓ في الكاتلوغ: الباركود، ثم الاسم مع الشركة.
///
/// الدواء نفسه ([selfId]) لا يُعرَض بديلاً عن نفسه. والمملوك أولاً: هو ما
/// يُعطى للزبون الآن.
List<AlternativeEntry> splitAlternatives(
  List<Medicine> alternatives,
  List<Medicine> owned, {
  String? selfId,
}) {
  final byBarcode = <String, Medicine>{};
  final byKey = <String, Medicine>{};
  for (final m in owned) {
    for (final t in m.barcode.split(',')) {
      final c = t.trim();
      if (c.isNotEmpty) byBarcode.putIfAbsent(c, () => m);
    }
    for (final k in _keys(m)) {
      byKey.putIfAbsent(k, () => m);
    }
  }

  Medicine? match(Medicine alt) {
    final byId = owned.where((m) => m.id == alt.id).firstOrNull;
    if (byId != null) return byId;
    for (final t in alt.barcode.split(',')) {
      final hit = byBarcode[t.trim()];
      if (hit != null) return hit;
    }
    for (final k in _keys(alt)) {
      final hit = byKey[k];
      if (hit != null) return hit;
    }
    return null;
  }

  final mine = <AlternativeEntry>[];
  final rest = <AlternativeEntry>[];
  for (final alt in alternatives) {
    final m = match(alt);
    if (selfId != null && (alt.id == selfId || m?.id == selfId)) continue;
    (m != null ? mine : rest).add(AlternativeEntry(alternative: alt, owned: m));
  }
  return [...mine, ...rest];
}

/// بالأسماء التجارية وحدها — **لا الاسم العلمي**: البدائل كلّها تشترك فيه
/// بالتعريف، فمطابقته كانت تجعل كل بديلٍ من الشركة نفسها «موجوداً عندي».
Set<String> _keys(Medicine m) => nameManufacturerKeys(
      [m.brandName, m.brandNameArabic, m.foreignName],
      m.manufacturerName ?? '',
    );
