/// ما الخطأ في بيانات الدواء. الرمزُ هو ما يعرفه الخادم.
enum MedicineIssue {
  netPrice('net_price', 'سعر النت'),
  publicPrice('public_price', 'سعر العموم'),
  composition('composition', 'التركيب'),
  barcode('barcode', 'الباركود'),
  name('name', 'الاسم'),
  company('company', 'الشركة'),
  other('other', 'غير ذلك');

  const MedicineIssue(this.code, this.label);

  final String code;
  final String label;

  /// الدواءُ غيرُ موجودٍ أصلاً — بلاغٌ بلا اختيار، فليس بين الخيارات.
  static const String missingCode = 'missing';
}

/// بلاغٌ يصل فريقَ التطبيق: دواءٌ ناقص، أو بيانٌ خاطئ في دواءٍ موجود.
class MedicineIssueReport {
  const MedicineIssueReport({
    required this.issues,
    required this.source,
    this.catalogItemId,
    this.medicineName = '',
    this.barcode = '',
    this.correctValue = '',
    this.note = '',
  });

  final List<String> issues;
  final String source;
  final String? catalogItemId;
  final String medicineName;
  final String barcode;
  final String correctValue;
  final String note;

  Map<String, dynamic> toJson() => {
        'issues': issues,
        'catalogItemId': catalogItemId,
        'medicineName': medicineName.trim(),
        'barcode': barcode.trim(),
        'correctValue': correctValue.trim(),
        'note': note.trim(),
        'source': source,
      };
}
