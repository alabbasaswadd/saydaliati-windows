import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/money/money_precision.dart';

/// دقّةُ المبالغ بالعملة: الليرةُ صحيحة، والدولارُ منزلتان.
void main() {
  group('decimalsFor', () {
    test('العملاتُ التي لا تُكسَر صفرٌ، وما عداها منزلتان', () {
      expect(MoneyPrecision.decimalsFor('SYP'), 0);
      expect(MoneyPrecision.decimalsFor('syp'), 0, reason: 'الكودُ لا يُحسّس');
      expect(MoneyPrecision.decimalsFor('LBP'), 0);
      expect(MoneyPrecision.decimalsFor('USD'), 2);
      expect(MoneyPrecision.decimalsFor('EUR'), 2);
    });

    test('كودٌ غائب يُعامَل معاملةَ عملةٍ بكسور', () {
      expect(MoneyPrecision.decimalsFor(null), 2);
      expect(MoneyPrecision.decimalsFor(''), 2);
    });
  });

  group('round', () {
    test('الليرةُ تُقرَّب إلى رقمٍ صحيح', () {
      expect(MoneyPrecision.round(1836.64, 'SYP'), 1837);
      expect(MoneyPrecision.round(1836.4, 'SYP'), 1836);
      expect(MoneyPrecision.round(0.5, 'SYP'), 1);
    });

    test('الدولارُ إلى منزلتين', () {
      expect(MoneyPrecision.round(12.3456, 'USD'), 12.35);
      expect(MoneyPrecision.round(12.344, 'USD'), 12.34);
      expect(MoneyPrecision.round(12, 'USD'), 12);
    });

    test('مجموعُ أسطرٍ مُقرَّبة يساوي المعروض', () {
      // ثلاثةُ أسطرٍ بكسورٍ لا تُدفع: لو جُمعت خاماً لظهر إجماليٌّ لا يطابق
      // ما تقرؤه الأسطر.
      const raw = [33.4, 33.4, 33.4];
      final shown = [for (final v in raw) MoneyPrecision.round(v, 'SYP')];
      expect(shown, [33, 33, 33]);
      expect(shown.reduce((a, b) => a + b), 99);
    });
  });

  group('inputFormatters', () {
    String type(String code, String text) {
      var value = const TextEditingValue();
      for (final ch in text.split('')) {
        final next = TextEditingValue(
          text: value.text + ch,
          selection: TextSelection.collapsed(offset: value.text.length + 1),
        );
        var result = next;
        for (final f in MoneyPrecision.inputFormatters(code)) {
          result = f.formatEditUpdate(value, result);
        }
        value = result;
      }
      return value.text;
    }

    test('الليرةُ لا تقبل فاصلةً عشرية أصلاً', () {
      expect(type('SYP', '1500'), '1500');
      expect(type('SYP', '15.75'), '1575', reason: 'الفاصلةُ تُرفَض عند الكتابة');
    });

    test('الدولارُ يقبل منزلتين لا أكثر', () {
      expect(type('USD', '12.34'), '12.34');
      expect(type('USD', '12.345'), '12.34', reason: 'الثالثةُ تُرفض');
      expect(type('USD', '1.2.3'), '1.23', reason: 'فاصلةٌ ثانية تُرفض');
    });
  });
}
