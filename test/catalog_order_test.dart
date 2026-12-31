import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';

void main() {
  late AppDatabase db;
  late CatalogLocalDataSource local;

  Map<String, dynamic> drug(int id, String name, {num net = 0}) => {
        'id': '$id',
        'sakoCode': 'C$id',
        'brandName': name,
        'manufacturerName': 'شركة',
        // سعرُ النت باسميه: خادمٌ أقدم يرسل أحدَهما صفراً.
        'netPrice': id.isOdd ? net : 0,
        'pricePharmacist': id.isOdd ? 0 : net,
      };

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    local = CatalogLocalDataSource(db: db);
    await local.upsertAll([
      drug(1, 'Aspirin'),
      drug(2, 'سيتامول'),
      drug(3, 'Zinc', net: 5),
      drug(4, 'بانادول', net: 1),
    ]);
  });
  tearDown(() => db.close());

  test('ما له سعر نت أوّلاً، ثم العربيّ، ثم الاسم', () async {
    const expected = ['بانادول', 'Zinc', 'سيتامول', 'Aspirin'];
    expect((await local.page(limit: 10, offset: 0)).map((i) => i.brandName),
        expected);
    expect((await local.byManufacturer('شركة')).map((i) => i.brandName),
        expected);
    final second = await local.page(limit: 2, offset: 2);
    expect(second.map((i) => i.brandName), expected.skip(2));
  });

  test('الترتيب يقرأ الفهرس لا يفرز الجدول', () async {
    final plan = await db.customSelect(
      'EXPLAIN QUERY PLAN SELECT id FROM cache_entries '
      "WHERE entity_type = 'catalog' AND tenant_id = 'global' "
      'ORDER BY ${(AppDatabase.catalogRank as CustomExpression<int>).content}, name, id '
      'LIMIT 5',
    ).get();
    final text = plan.map((r) => r.data['detail']).join(' | ');
    expect(text, contains('cache_entries_catalog_price_rank'));
    expect(text, isNot(contains('TEMP B-TREE')));
  });
}
