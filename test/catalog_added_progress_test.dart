import 'dart:convert';

// `isNull` يتصادم مع مُطابِق الاختبارات الذي يحمل الاسم نفسه.
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';

/// «المضاف من الكاتلوغ إلى أدويتي» يُحسَب الآن من الأعمدة المفهرَسة بدل فكّ
/// حمولة كل صنف — والشرطُ قبل أيّ كلامٍ عن سرعة أن يكون **العدد هو هو**.
///
/// الحالات المغطّاة: المطابقة بالباركود (ومنه المتعدّد بفواصل)، والمطابقة
/// بالاسم والشركة حين لا باركود، وعدمُ المطابقة حين يتّفق الاسم وتختلف
/// الشركة، ونسخةٌ محليّة بالصيغة القديمة (قبل الفاصل) تعود إلى المسار
/// القديم فلا ينقص العدّاد بصمت.

/// صنفُ كتالوغ كما يُخزَّن في المرآة المحلية.
({
  String id,
  String brand,
  String arabic,
  String generic,
  String barcode,
  String manufacturer,
})
_item(int i, {String barcode = '', String manufacturer = 'شركة أ'}) => (
  id: 'c$i',
  brand: 'Brand $i',
  arabic: 'دواء $i',
  generic: 'Generic $i',
  barcode: barcode,
  manufacturer: manufacturer,
);

Future<void> _seed(
  AppDatabase db,
  List<
    ({
      String id,
      String brand,
      String arabic,
      String generic,
      String barcode,
      String manufacturer,
    })
  >
  items, {

  /// الصيغة القديمة: الأسماء مدموجةٌ بفراغ لا بالفاصل.
  bool legacyNameFormat = false,
}) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  final sep = legacyNameFormat ? ' ' : catalogNameSeparator;
  await db.batch((b) {
    b.insertAll(db.cacheEntries, [
      for (final it in items)
        CacheEntriesCompanion.insert(
          entityType: 'catalog',
          id: it.id,
          tenantId: 'global',
          name: Value([it.brand, it.arabic, '', it.generic].join(sep)),
          code: Value(it.barcode),
          parentId: Value(it.manufacturer),
          payloadJson: jsonEncode({
            'id': it.id,
            'brandName': it.brand,
            'brandNameArabic': it.arabic,
            'foreignName': '',
            'genericName': it.generic,
            'barcode': it.barcode,
            'manufacturerName': it.manufacturer,
          }),
          syncedAt: now,
        ),
    ]);
  });
}

Medicine _mine(int i, {String barcode = '', String manufacturer = 'شركة أ'}) =>
    Medicine(
      id: 'm$i',
      brandName: 'Brand $i',
      brandNameArabic: 'دواء $i',
      genericName: 'Generic $i',
      barcode: barcode,
      dosageForm: DosageForm.tablet,
      categoryId: 'c',
      manufacturerId: 'f',
      manufacturerName: manufacturer,
      units: const [],
    );

class _Mine extends MedicineCatalog {
  _Mine(this.meds);
  final List<Medicine> meds;
  @override
  Future<List<Medicine>> build() async => meds;
}

Future<({int added, int total})?> _progress(
  AppDatabase db,
  List<Medicine> mine,
) async {
  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      medicineCatalogProvider.overrideWith(() => _Mine(mine)),
    ],
  );
  addTearDown(container.dispose);
  // مفاتيح المطابقة مشتقّةٌ من أدويتي، فتُقرأ بعد أن تجهز القائمة.
  await container.read(medicineCatalogProvider.future);
  return container.read(catalogAddedProgressProvider.future);
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('كتالوغٌ فارغ يعيد null لا نسبةً من صفر', () async {
    expect(await _progress(db, const []), isNull);
  });

  test('بلا أدوية عندي: صفرٌ من الإجمالي', () async {
    await _seed(db, [for (var i = 0; i < 5; i++) _item(i)]);
    expect(await _progress(db, const []), (added: 0, total: 5));
  });

  test('المطابقة بالباركود', () async {
    await _seed(db, [
      _item(0, barcode: '111'),
      _item(1, barcode: '222'),
      _item(2, barcode: '333'),
    ]);
    final r = await _progress(db, [
      _mine(0, barcode: '111'),
      _mine(2, barcode: '333'),
    ]);
    expect(r, (added: 2, total: 3));
  });

  test('باركودٌ متعدّد بفواصل — من الطرفين', () async {
    await _seed(db, [
      _item(0, barcode: '111,112,113'),
      _item(1, barcode: '999'),
    ]);
    final r = await _progress(db, [_mine(0, barcode: '555, 112')]);
    expect(r, (added: 1, total: 2));
  });

  test('المطابقة بالاسم والشركة حين لا باركود', () async {
    await _seed(db, [_item(0), _item(1)]);
    final r = await _progress(db, [_mine(1)]);
    expect(r, (added: 1, total: 2));
  });

  // الاسم وحده لا يكفي: دواءٌ بالاسم نفسه من شركةٍ أخرى صنفٌ آخر.
  test('اسمٌ مطابق وشركةٌ مختلفة لا يُحتسَب', () async {
    await _seed(db, [_item(0, manufacturer: 'شركة ب')]);
    final r = await _progress(db, [_mine(0)]);
    expect(r, (added: 0, total: 1));
  });

  test('اختلافٌ في حالة الأحرف والفراغات لا يُفسد المطابقة', () async {
    await _seed(db, [
      (
        id: 'c0',
        brand: '  BRAND   0 ',
        arabic: 'دواء 0',
        generic: 'g',
        barcode: '',
        manufacturer: ' شركة   أ ',
      ),
    ]);
    final r = await _progress(db, [_mine(0)]);
    expect(r, (added: 1, total: 1));
  });

  // نسخةٌ لم تُزامَن بعد تحديث التطبيق: أسماؤها مدموجةٌ بفراغ. المسار الجديد
  // لا يفكّها، فيجب أن يرتدّ إلى المسار القديم بدل أن يُنقص العدّاد بصمت.
  test('الصيغة القديمة ترتدّ إلى المسار القديم بلا نقصٍ في العدّ', () async {
    await _seed(db, [_item(0), _item(1), _item(2)], legacyNameFormat: true);
    final r = await _progress(db, [_mine(0), _mine(2)]);
    expect(r, (added: 2, total: 3));
  });
}
