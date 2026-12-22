import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';

void main() {
  group('ExpiryMonth.parse', () {
    test('month/year forms resolve to the last day of the month', () {
      expect(ExpiryMonth.parse('05/2027'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('5/27'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('5-2027'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('5.27'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('5 27'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('0527'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('052027'), DateTime(2027, 5, 31));
    });

    test('Arabic-Indic digits are accepted', () {
      expect(ExpiryMonth.parse('٠٥/٢٠٢٧'), DateTime(2027, 5, 31));
      expect(ExpiryMonth.parse('۱۱/۲۸'), DateTime(2028, 11, 30));
    });

    test('February and December edges', () {
      expect(ExpiryMonth.parse('02/2028'), DateTime(2028, 2, 29));
      expect(ExpiryMonth.parse('02/2027'), DateTime(2027, 2, 28));
      expect(ExpiryMonth.parse('12/2027'), DateTime(2027, 12, 31));
    });

    test('ambiguous or invalid input is rejected', () {
      expect(ExpiryMonth.parse(''), isNull);
      expect(ExpiryMonth.parse('13/2027'), isNull);
      expect(ExpiryMonth.parse('0/2027'), isNull);
      expect(ExpiryMonth.parse('5/202'), isNull);
      expect(ExpiryMonth.parse('527'), isNull);
      expect(ExpiryMonth.parse('05/2027/1'), isNull);
      expect(ExpiryMonth.parse('abc'), isNull);
      expect(ExpiryMonth.parse('05/1999'), isNull);
    });
  });

  test('format round-trips', () {
    final d = ExpiryMonth.parse('5/27')!;
    expect(ExpiryMonth.format(d), '05/2027');
    expect(ExpiryMonth.parse(ExpiryMonth.format(d)), d);
  });
}
