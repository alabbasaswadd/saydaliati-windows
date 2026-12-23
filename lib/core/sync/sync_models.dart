/// ردُّ `GET /Sync/{entityType}` — فرقُ نوعٍ واحد.
class EntityDelta {
  const EntityDelta({
    required this.modified,
    required this.deleted,
    required this.cursor,
    required this.hasMore,
    required this.resyncRequired,
  });

  factory EntityDelta.fromJson(Map<String, dynamic> json) => EntityDelta(
    modified: ((json['modified'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(),
    deleted: ((json['deleted'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    cursor: (json['cursor'] as num?)?.toInt() ?? 0,
    hasMore: json['hasMore'] == true,
    resyncRequired: json['resyncRequired'] == true,
  );

  final List<Map<String, dynamic>> modified;
  final List<String> deleted;
  final int cursor;
  final bool hasMore;

  /// الخادم يقول «لا فرقَ يُجدي»: [modified] هو النوعُ كاملاً، فيحلّ محلّ
  /// الكاش بدل أن يُدمَج فيه.
  final bool resyncRequired;

  bool get isEmpty => modified.isEmpty && deleted.isEmpty;
}

/// ردُّ `GET /Sync/cursor` — أعلى مؤشّرٍ لكل نوع.
class SyncCursors {
  const SyncCursors({required this.cursors, required this.prunedThrough});

  factory SyncCursors.fromJson(Map<String, dynamic> json) {
    final raw = (json['cursors'] as Map?) ?? const {};
    return SyncCursors(
      cursors: {
        for (final entry in raw.entries)
          entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
      },
      prunedThrough: (json['prunedThrough'] as num?)?.toInt() ?? 0,
    );
  }

  final Map<String, int> cursors;
  final int prunedThrough;

  /// هل تحرّك هذا النوع بعد [local]؟ نوعٌ لا ذكرَ له في السجلّ لم يتغيّر قطّ،
  /// فجهازٌ له مؤشّرٌ محفوظ عنه لا شيء يسحبه.
  bool changedSince(String entityType, int? local) {
    final head = cursors[entityType];
    if (local == null) return true;
    if (local < prunedThrough) return true;
    if (head == null) return false;
    return head > local;
  }
}
