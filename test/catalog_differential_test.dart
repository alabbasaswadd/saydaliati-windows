import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';
import 'package:saydaliati/features/catalog/data/catalog_remote_data_source.dart';
import 'package:saydaliati/features/catalog/data/catalog_sync_service.dart';

/// تحديثُ الكاتلوغ تفاضليّ — في المزامنة وفي إعادة التخزين سواءً.
///
/// المختبَرُ هنا ما يُميّز «التفاضليّ» عن «الكامل»: المؤشّرُ يُرسَل فيُسحب ما
/// بعده وحده، وإعادةُ التخزين لا تُنزّل الكاتلوغَ من أوّله، والختمان يُحفظان
/// فيُعرف التأخّرُ بلا سؤال الشبكة.
void main() {
  late AppDatabase db;
  late CatalogLocalDataSource local;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    local = CatalogLocalDataSource(db: db);
  });

  tearDown(() => db.close());

  Map<String, dynamic> item(String id, {bool active = true}) => {
    'id': id,
    'brandName': 'Panadol $id',
    'isActive': active,
  };

  test('أوّل مزامنة: بلا مؤشّر، ثمّ يُحفظ المؤشّر والختمان', () async {
    final remote = _FakeRemote(
      check: CatalogUpdateCheck(
        needsUpdate: true,
        count: 2,
        lastUpdatedOn: DateTime(2026, 12, 20, 10),
      ),
      pages: [
        CatalogSyncPage(
          items: [item('a'), item('b')],
          cursor: DateTime(2026, 12, 20, 10),
          cursorId: 'b',
          hasMore: false,
        ),
      ],
    );

    final outcome = await CatalogSyncService(remote, local).sync();

    expect(outcome.didChange, isTrue);
    expect(await local.count(), 2);
    expect(remote.asked.first.since, isNull, reason: 'لا مؤشّرَ في الأولى');

    final fresh = await CatalogSyncService(remote, local).freshness();
    expect(fresh.serverAt, DateTime(2026, 12, 20, 10));
    expect(fresh.localAt, isNotNull);
  });

  test('المزامنةُ التالية ترسل المؤشّر فتسحب الجديدَ وحده', () async {
    await local.upsertAll([item('a')]);
    await local.saveCursor(DateTime(2026, 12, 20, 10), 'a');

    final remote = _FakeRemote(
      check: CatalogUpdateCheck(
        needsUpdate: true,
        count: 2,
        lastUpdatedOn: DateTime(2026, 12, 22),
      ),
      pages: [
        CatalogSyncPage(
          items: [item('b')],
          cursor: DateTime(2026, 12, 22),
          cursorId: 'b',
          hasMore: false,
        ),
      ],
    );

    await CatalogSyncService(remote, local).sync();

    expect(remote.asked.single.since, DateTime(2026, 12, 20, 10));
    expect(remote.asked.single.sinceId, 'a');
    expect(await local.count(), 2, reason: 'أُضيف الجديدُ ولم يُمسَّ القديم');
  });

  test('إعادةُ التخزين تفاضلية: المؤشّرُ يبقى ولا يُنزَّل الكاتلوغ كاملاً',
      () async {
    await local.upsertAll([item('a'), item('b')]);
    await local.saveCursor(DateTime(2026, 12, 20, 10), 'b');

    final remote = _FakeRemote(
      check: const CatalogUpdateCheck(
        needsUpdate: false,
        count: 2,
        lastUpdatedOn: null,
      ),
      pages: [
        CatalogSyncPage(
          items: [item('c')],
          cursor: DateTime(2026, 12, 23),
          cursorId: 'c',
          hasMore: false,
        ),
      ],
    );

    final outcome = await CatalogSyncService(remote, local).restore();

    expect(remote.checks, 0, reason: 'إعادةُ التخزين تتخطّى الفحص');
    expect(remote.asked.single.since, DateTime(2026, 12, 20, 10),
        reason: 'المؤشّرُ يُرسَل كما هو — لا سحبَ من أوّل الكاتلوغ');
    expect(outcome.changedCount, 1);
    expect(await local.count(), 3);
  });

  test('مرآةٌ فارغة: المؤشّرُ يُمحى فيبدأ التنزيلُ من الأوّل', () async {
    await local.saveCursor(DateTime(2026, 12, 20, 10), 'b');

    final remote = _FakeRemote(
      check: const CatalogUpdateCheck(
        needsUpdate: true,
        count: 1,
        lastUpdatedOn: null,
      ),
      pages: [
        CatalogSyncPage(
          items: [item('a')],
          cursor: DateTime(2026, 12, 23),
          cursorId: 'a',
          hasMore: false,
        ),
      ],
    );

    await CatalogSyncService(remote, local).restore();

    expect(remote.asked.single.since, isNull,
        reason: 'مؤشّرٌ بلا صفوفٍ كذبةٌ تُمحى');
  });

  test('المؤرشَفُ يُحذف من المرآة لا يُترك معروضاً', () async {
    await local.upsertAll([item('a'), item('b')]);
    await local.saveCursor(DateTime(2026, 12, 20), 'b');

    final remote = _FakeRemote(
      check: const CatalogUpdateCheck(
        needsUpdate: true,
        count: 1,
        lastUpdatedOn: null,
      ),
      pages: [
        CatalogSyncPage(
          items: [item('b', active: false)],
          cursor: DateTime(2026, 12, 23),
          cursorId: 'b',
          hasMore: false,
        ),
      ],
    );

    await CatalogSyncService(remote, local).sync();

    expect(await local.count(), 1);
  });
}

/// خادمُ كاتلوغٍ مزيّف: يُسجّل بأيّ مؤشّرٍ سُئل، ويردّ صفحاتِه بالترتيب.
class _FakeRemote implements CatalogRemoteDataSource {
  _FakeRemote({required this.check, required this.pages});

  final CatalogUpdateCheck check;
  final List<CatalogSyncPage> pages;

  final List<({DateTime? since, String? sinceId})> asked = [];
  int checks = 0;

  @override
  Future<CatalogUpdateCheck> checkUpdate({DateTime? since, int? count}) async {
    checks++;
    return check;
  }

  @override
  Future<CatalogSyncPage> syncPage({
    DateTime? since,
    String? sinceId,
    int take = 1000,
  }) async {
    asked.add((since: since, sinceId: sinceId));
    return pages[asked.length - 1 < pages.length ? asked.length - 1 : pages.length - 1];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
