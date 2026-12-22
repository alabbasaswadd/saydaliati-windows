import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/features/alternatives/alternatives_split.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';

Medicine _m(String id,
        {String brand = 'X', String barcode = '', String company = 'C'}) =>
    Medicine(
      id: id,
      brandName: brand,
      genericName: 'Paracetamol',
      barcode: barcode,
      dosageForm: DosageForm.values.first,
      categoryId: 'c',
      manufacturerName: company,
    );

void main() {
  test('owned first, matched by barcode or name+company; self excluded', () {
    final owned = [
      _m('mine1', brand: 'Panadol', barcode: '111'),
      _m('mine2', brand: 'Adol', company: 'Julphar'),
    ];
    final alts = [
      _m('cat-a', brand: 'Fevadol'), // غير موجود
      _m('cat-b', brand: 'Adol', company: 'Julphar'), // بالاسم والشركة
      _m('cat-c', brand: 'Other', barcode: '999,111'), // بالباركود
      _m('cat-self', brand: 'Panadol', barcode: '111'), // الدواء نفسه
    ];
    final r = splitAlternatives(alts, owned, selfId: 'mine1');
    // cat-c يطابق mine1 (الدواء نفسه) بالباركود ← يُستبعَد مع cat-self.
    expect(r.map((e) => e.alternative.id).toList(), ['cat-b', 'cat-a']);
    expect(r.first.owned?.id, 'mine2');
    expect(r.last.isOwned, isFalse);
  });
}
