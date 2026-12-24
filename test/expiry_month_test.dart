import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';

void main() {
  group('ExpiryMonth.parse', () {
    test('شهر/سنة يبقى آخرَ الشهر', () {
      expect(ExpiryMonth.parse('05/2027'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('5/27'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('052027'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('٠٥/٢٠٢٧'), DateTime(2027, 5, 31));
    });

    test('يوم/شهر/سنة يُقرأ بيومه', () {
      expect(ExpiryMonth.parse('15/05/2027'), DateTime(2027, 5, 15));
      expect(ExpiryMonth.parse('15/5/27'), DateTime(2027, 5, 15));
      expect(ExpiryMonth.parse('1-2-2027'), DateTime(2027, 2, 1));
    });

    test('يومٌ خارج شهره يُرفض لا يُخمَّن', () {
      expect(ExpiryMonth.parse('32/05/2027'), isNull);
      expect(ExpiryMonth.parse('30/02/2027'), isNull);
      expect(ExpiryMonth.parse('29/02/2028'), DateTime(2028, 2, 29)); // كبيسة
    });
  });

  group('ExpiryMonth.format', () {
    test('آخرُ الشهر يُعرض شهراً/سنة، ويومٌ مقصود يُعرض كاملاً', () {
      expect(ExpiryMonth.format(DateTime(2027, 5, 31)), '05/2027');
      expect(ExpiryMonth.format(DateTime(2027, 2, 28)), '02/2027');
      expect(ExpiryMonth.format(DateTime(2027, 5, 15)), '15/05/2027');
    });

    test('جولةُ نصٍّ كاملة لا تُضيع اليوم', () {
      final picked = DateTime(2027, 5, 15);
      expect(ExpiryMonth.parse(ExpiryMonth.format(picked)), picked);
      final endOfMonth = DateTime(2027, 5, 31);
      expect(ExpiryMonth.parse(ExpiryMonth.format(endOfMonth)), endOfMonth);
    });
  });
}
