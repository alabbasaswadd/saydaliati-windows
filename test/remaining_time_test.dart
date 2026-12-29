import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/shared/utils/remaining_time.dart';

void main() {
  String at(int days, [DateTime? now]) =>
      remainingTimeLabel(days, now: now ?? DateTime(2026, 12, 29, 15));

  test('المتبقّي يُقرأ أياماً ثم أشهراً ثم سنوات', () {
    expect(at(0), 'اليوم');
    expect(at(1), '1 يوم');
    expect(at(5), '5 أيام');
    expect(at(30), '30 يوم');
    expect(at(31), '1 شهر');
    // 2027-03-21
    expect(at(82), '2 شهر و 21 يوم');
    // 2027-12-29 ثم 2028-03-29
    expect(at(365), '1 سنة');
    expect(at(456), '1 سنة و 3 أشهر');
  });

  test('المنتهي: منذ كم', () {
    expect(at(-1), 'منذ 1 يوم');
    expect(at(-4), 'منذ 4 أيام');
    expect(at(-31), 'منذ 1 شهر و 1 يوم');
  });

  test('لا أيام سالبة ولا صفرية عند أيّ يومِ بدءٍ أو مدّة', () {
    for (var start = 0; start < 366; start += 5) {
      final now = DateTime(2027, 1, 1 + start);
      for (var d = 1; d < 800; d++) {
        final label = at(d, now);
        expect(label, isNotEmpty);
        expect(label, isNot(matches(RegExp(r'-|(^| )0 '))));
      }
    }
  });
}
