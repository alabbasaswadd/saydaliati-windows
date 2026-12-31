import 'package:flutter/foundation.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// ما فعله المستخدم. الرموزُ هي نفسُها في الخادم.
enum EventAction {
  add('add', 'إضافة'),
  update('update', 'تعديل'),
  delete('delete', 'حذف');

  const EventAction(this.code, this.label);

  final String code;
  final String label;

  static EventAction parse(Object? code) =>
      values.firstWhere((a) => a.code == code, orElse: () => update);
}

/// حدثٌ واحد في السجل: مَن فعل ماذا ومتى.
@immutable
class EventLogEntry {
  const EventLogEntry({
    required this.id,
    required this.occurredOn,
    required this.userName,
    required this.action,
    required this.summary,
    this.changesCount = 0,
  });

  factory EventLogEntry.fromJson(Map<String, dynamic> json) => EventLogEntry(
        id: '${json['id']}',
        occurredOn: DateTime.parse(json['occurredOn'] as String).toLocal(),
        userName: json['userName'] as String? ?? '',
        action: EventAction.parse(json['action']),
        summary: json['summary'] as String? ?? '',
        changesCount: (json['changesCount'] as num?)?.toInt() ?? 0,
      );

  final String id;

  /// بتوقيت الجهاز.
  final DateTime occurredOn;
  final String userName;
  final EventAction action;

  /// «أحمد: إضافة فاتورة بيع رقم 15».
  final String summary;
  final int changesCount;

  /// الملخّصُ بلا اسم المستخدم، حيث يُعرض الاسمُ وحده بجانبه.
  String get title {
    final prefix = '$userName: ';
    return summary.startsWith(prefix)
        ? summary.substring(prefix.length)
        : summary;
  }
}

@immutable
class EventLogPageData {
  const EventLogPageData({required this.items, required this.hasMore});

  factory EventLogPageData.fromJson(Map<String, dynamic> json) =>
      EventLogPageData(
        items: [
          for (final e in json['items'] as List<dynamic>? ?? const [])
            EventLogEntry.fromJson(e as Map<String, dynamic>),
        ],
        hasMore: json['hasMore'] as bool? ?? false,
      );

  final List<EventLogEntry> items;
  final bool hasMore;
}

@immutable
class EventLogDetails {
  const EventLogDetails({required this.entry, required this.changes});

  factory EventLogDetails.fromJson(Map<String, dynamic> json) =>
      EventLogDetails(
        entry: EventLogEntry.fromJson(json),
        changes: [
          for (final c in json['changes'] as List<dynamic>? ?? const [])
            EventLogChange.fromJson(c as Map<String, dynamic>),
        ],
      );

  final EventLogEntry entry;
  final List<EventLogChange> changes;

  /// الخادمُ يحفظ أول التغييرات فقط في العمليات الكبيرة.
  int get omittedChanges => entry.changesCount > changes.length
      ? entry.changesCount - changes.length
      : 0;
}

/// سجلٌّ واحد تأثّر بالحدث: الفاتورةُ نفسها أو أحدُ أسطرها.
@immutable
class EventLogChange {
  const EventLogChange({
    required this.action,
    required this.entityName,
    required this.targetName,
    required this.fields,
  });

  factory EventLogChange.fromJson(Map<String, dynamic> json) => EventLogChange(
        action: EventAction.parse(json['action']),
        entityName: json['entityName'] as String? ?? '',
        targetName: json['targetName'] as String? ?? '',
        fields: [
          for (final f in json['fields'] as List<dynamic>? ?? const [])
            EventLogField.fromJson(f as Map<String, dynamic>),
        ],
      );

  final EventAction action;
  final String entityName;
  final String targetName;
  final List<EventLogField> fields;

  String get title => [
        action.label,
        if (entityName.isNotEmpty) entityName,
        if (targetName.isNotEmpty) targetName,
      ].join(' ');
}

@immutable
class EventLogField {
  const EventLogField({required this.label, this.oldValue, this.newValue});

  factory EventLogField.fromJson(Map<String, dynamic> json) => EventLogField(
        label: json['label'] as String? ?? json['field'] as String? ?? '',
        oldValue: json['oldValue'] as String?,
        newValue: json['newValue'] as String?,
      );

  final String label;
  final String? oldValue;
  final String? newValue;
}

final _isoDate = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:');
final _decimal = RegExp(r'^-?\d+\.\d+$');

/// القيمةُ كما تُقرأ: الخادمُ يرسلها نصّاً خاماً.
String eventValueText(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '—';
  if (raw == 'true') return 'نعم';
  if (raw == 'false') return 'لا';
  if (_isoDate.hasMatch(raw)) {
    final date = DateTime.tryParse(raw);
    if (date == null) return raw;
    // منتصفُ الليل بالضبط تاريخٌ بلا وقت (صلاحية مثلاً): لا يُزاح بالتوقيت.
    if (date.hour == 0 && date.minute == 0 && date.second == 0) {
      return raw.substring(0, 10);
    }
    return AppDate.ymdHm(date.toLocal());
  }
  if (_decimal.hasMatch(raw)) return Formatters.number(num.parse(raw));
  return raw;
}

/// ما يُضيّق السجل. مفتاحُ مزوّدٍ، فالمساواةُ بالقيمة.
@immutable
class EventLogFilter {
  const EventLogFilter({this.action, this.userId, this.fromIso, this.toIso});

  final EventAction? action;
  final String? userId;
  final String? fromIso;
  final String? toIso;

  Map<String, dynamic> toQuery({required int page, required int pageSize}) => {
        'page': page,
        'pageSize': pageSize,
        'action': ?action?.code,
        'userId': ?userId,
        'from': ?fromIso,
        'to': ?toIso,
      };

  @override
  bool operator ==(Object other) =>
      other is EventLogFilter &&
      other.action == action &&
      other.userId == userId &&
      other.fromIso == fromIso &&
      other.toIso == toIso;

  @override
  int get hashCode => Object.hash(action, userId, fromIso, toIso);
}
