/// سحبُ نوعٍ كاملاً من الخادم — الجدولُ كلُّه لا صفحتُه الأولى.
typedef FullPull = Future<List<Map<String, dynamic>>> Function();

/// يستنفد نقطةً مُصفَّحة (`limit`/`offset`) ويُرجع صفوفَها كلَّها.
///
/// **الصفحةُ الأولى ليست الجدول.** كان السحبُ الكامل يطلب صفحةً واحدةً بحدٍّ
/// ثابت — ألفَ دواء، خمسةَ آلاف صنفِ مخزون — ثمّ يُحلّها محلَّ الكاش كلِّه
/// (`EntityCache.replaceAll`). فصيدليةٌ تجاوزت الحدّ كان ما زاد عنه يُحذف من
/// نسختها المحلّية في كلّ مزامنة، ولا يظهر إلا ما دامت الشبكةُ قائمة.
///
/// والتوقّفُ عند صفحةٍ أقصرَ من الحدّ: هو جوابُ «لا مزيد» الوحيد الذي تعطيه
/// نقطةٌ لا تردّ `hasMore`. و[maxPages] شبكةُ أمانٍ وحدها — نقطةٌ تتجاهل
/// `offset` كانت ستدور بلا نهاية وهي تُعيد الصفحةَ الأولى.
Future<List<Map<String, dynamic>>> pullAllPages(
  Future<List<Map<String, dynamic>>> Function(int limit, int offset)
  fetchPage, {
  int limit = 1000,
  int maxPages = 100,
}) async {
  // **المعرّفُ مفتاحٌ لا سطر.** صفحاتٌ تتزحزح بين طلبين (صفٌّ أُدرج أثناء
  // السحب يُزيح ما بعده) تُعيد الصفَّ نفسه في صفحتين، و`replaceAll` تُدرج
  // بلا استبدال فترمي على المعرّف المكرَّر وتُسقط السحبةَ كلَّها.
  final byId = <String, Map<String, dynamic>>{};
  // صفٌّ بلا معرّف لا يُقارَن بغيره، فيُمرَّر كما جاء بدل أن يُسقَط.
  final idless = <Map<String, dynamic>>[];

  for (var page = 0; page < maxPages; page++) {
    final rows = await fetchPage(limit, page * limit);
    final seenBefore = byId.length + idless.length;

    for (final row in rows) {
      final id = row['id']?.toString();
      if (id == null || id.isEmpty) {
        idless.add(row);
        continue;
      }
      byId[id] = row;
    }

    if (rows.length < limit) break;

    // صفحةٌ ممتلئة لم تأتِ بصفٍّ جديد: نقطةٌ تتجاهل `offset` وتُعيد أوّلَها
    // أبداً. الخروجُ هنا بما جُمع، لا مئةُ طلبٍ على الصفحة نفسها.
    if (byId.length + idless.length == seenBefore) break;
  }

  return [...byId.values, ...idless];
}
