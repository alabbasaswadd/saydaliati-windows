import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/shortages/shortages.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('بايتات PDF النواقص تُبنى بعربيةٍ وملاحظاتٍ وأسطرٍ كثيرة', () async {
    final items = [
      for (var i = 1; i <= 40; i++)
        Shortage(
          id: '$i',
          medicineName: i % 3 == 0
              ? 'Panadol Extra باندول 500mg رقم $i'
              : 'باراسيتامول ٥٠٠ ملغ صنف رقم $i',
          quantity: i.toDouble(),
          note: i.isEven ? 'العبوةُ الكبيرةُ مطلوبةٌ حتماً' : '',
          createdOn: DateTime(2026, 12, 25, 3, 6),
          createdBy: 'الكاشير',
        ),
    ];
    final bytes = await buildShortagesPdfBytes(
      items,
      pharmacyName: 'صيدلية الاختبار',
    );
    expect(bytes.length, greaterThan(5000));
  });
}
