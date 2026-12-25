import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/offline/cache/json_entity_cache.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/core/sync/delta_sync_service.dart';
import 'package:saydaliati/core/sync/sync_cursor_store.dart';
import 'package:saydaliati/core/sync/sync_models.dart';

/// المزامنة التفاضلية: ما يصل من الخادم يُكتب في الكاش، والمؤشّر لا يتقدّم
/// إلا بقدر ما كُتب.
///
/// المختبَرُ هنا ليس «هل تُفكّ الحمولة» بل قواعدُ السلامة التي بُني عليها
/// الكاش: عطلٌ لا يُقدّم المؤشّر (فلا صفَّ يسقط بين محاولتين)، وردٌّ فارغ لا
/// يمحو كاشاً عامراً، وحدُّ صفحةٍ لا يُدخلنا حلقةً لا تنتهي.
void main() {
  late AppDatabase db;
  late SyncCursorStore cursors;
  late EntityCache<Map<String, dynamic>> cache;

  const type = 'medicines';
  const tenant = 't1';

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    cursors = SyncCursorStore(db: db, tenantId: tenant);
    cache = jsonEntityCache(db: db, tenantId: tenant, entityType: type);
  });

  tearDown(() => db.close());

  DeltaSyncService serviceWith(_FakeApi api) => DeltaSyncService(
        api: api,
        cursors: cursors,
        caches: {type: cache},
      );

  Future<List<String>> cachedIds() async =>
      (await cache.getAll()).map((m) => m['id'].toString()).toList()..sort();

  test('أوّل سحبة: لا `since` تُرسَل، والنوعُ يأتي كاملاً ويُحفظ المؤشّر',
      () async {
    final api = _FakeApi([
      _reply(modified: [
        {'id': 'a'},
        {'id': 'b'},
      ], cursor: 7, resyncRequired: true),
    ]);

    final outcome = await serviceWith(api).syncType(type);

    expect(outcome.changed, isTrue);
    expect(await cachedIds(), ['a', 'b']);
    expect(await cursors.read(type), 7);
    expect(api.calls.single['since'], isNull,
        reason: 'غيابُ `since` هو ما يقول للخادم «لم أزامن قطّ»');
  });

  test('المؤشّر صفراً يُرسَل صفراً، لا يُحذف', () async {
    await cursors.write(type, 0);
    final api = _FakeApi([_reply(cursor: 0)]);

    await serviceWith(api).syncType(type);

    expect(api.calls.single['since'], 0,
        reason: 'صفرٌ مؤشّرٌ صحيح: «زامنتُ وسجلُّ الخادم كان فارغاً». '
            'وحذفُه يجعل كلَّ فتحةٍ على خادمٍ جديد تسحب الجداول كاملةً');
  });

  test('الفرق: المعدَّل يُكتب، والمحذوف يُسقَط، والمؤشّر يتقدّم', () async {
    await cache.upsertAll([
      {'id': 'a', 'v': 1},
      {'id': 'b', 'v': 1},
    ]);
    await cursors.write(type, 10);

    final api = _FakeApi([
      _reply(
        modified: [
          {'id': 'a', 'v': 2},
          {'id': 'c', 'v': 1},
        ],
        deleted: ['b'],
        cursor: 20,
      ),
    ]);

    final outcome = await serviceWith(api).syncType(type);

    expect(outcome.changed, isTrue);
    expect(await cachedIds(), ['a', 'c']);
    expect((await cache.getById('a'))!['v'], 2);
    expect(await cursors.read(type), 20);
  });

  test('عطلٌ أثناء السحب لا يُقدّم المؤشّر ولا يمسّ الكاش', () async {
    await cache.upsertAll([
      {'id': 'a'},
    ]);
    await cursors.write(type, 10);

    final outcome = await serviceWith(_FakeApi.failing()).syncType(type);

    expect(outcome.failed, isTrue);
    expect(await cachedIds(), ['a'], reason: 'الكاش كما هو');
    expect(await cursors.read(type), 10,
        reason: 'مؤشّرٌ تقدّم على عطلٍ يعني صفوفاً لا يسألها أحدٌ بعد اليوم');
  });

  test('«أعِد التحميل» بردٍّ فارغ لا يمحو كاشاً عامراً', () async {
    await cache.upsertAll([
      {'id': 'a'},
      {'id': 'b'},
    ]);
    await cursors.write(type, 10);

    final api = _FakeApi([_reply(cursor: 99, resyncRequired: true)]);
    final outcome = await serviceWith(api).syncType(type);

    expect(outcome.failed, isTrue);
    expect(await cachedIds(), ['a', 'b'],
        reason: 'عطلٌ عابر لا يُفرّغ أدويةَ صيدلية');
    expect(await cursors.read(type), 10);
  });

  test('«أعِد التحميل» بحمولةٍ يحلّ محلّ الكاش، لا يُدمَج فيه', () async {
    await cache.upsertAll([
      {'id': 'old'},
    ]);
    await cursors.write(type, 10);

    final api = _FakeApi([
      _reply(modified: [
        {'id': 'new'},
      ], cursor: 99, resyncRequired: true),
    ]);
    await serviceWith(api).syncType(type);

    expect(await cachedIds(), ['new'],
        reason: 'الصفُّ المحذوف على الخادم لا يبقى في الكاش بعد إعادة تحميل');
    expect(await cursors.read(type), 99);
  });

  test('الصفحات تتتابع ما دام `hasMore`، ثم تقف', () async {
    final api = _FakeApi([
      _reply(modified: [
        {'id': 'a'},
      ], cursor: 1, hasMore: true),
      _reply(modified: [
        {'id': 'b'},
      ], cursor: 2, hasMore: true),
      _reply(modified: [
        {'id': 'c'},
      ], cursor: 3),
    ]);

    await serviceWith(api).syncType(type);

    expect(await cachedIds(), ['a', 'b', 'c']);
    expect(await cursors.read(type), 3);
    expect(api.calls.length, 3);
    expect(api.calls.map((c) => c['since']).toList(), [null, 1, 2],
        reason: 'كلُّ صفحةٍ تنطلق من مؤشّر سابقتها');
  });

  test('`hasMore` دائمٌ بلا تقدّمٍ في المؤشّر لا يدور بلا نهاية', () async {
    // خادمٌ مختلّ: «بقي المزيد» وفي كل مرّة المؤشّر نفسه. بلا حدٍّ للصفحات
    // تصير هذه حلقةً تُغرق الخادم بالطلبات إلى أن يُقتل التطبيق.
    final api = _FakeApi.repeating(
      _reply(modified: [
        {'id': 'a'},
      ], cursor: 5, hasMore: true),
    );

    await serviceWith(api).syncType(type);

    expect(api.calls.length, lessThanOrEqualTo(200));
  });

  group('SyncCursors.changedSince', () {
    const head = SyncCursors(cursors: {'medicines': 10}, prunedThrough: 0);

    test('بلا مؤشّرٍ محفوظ ⇒ يلزم سحب', () {
      expect(head.changedSince('medicines', null), isTrue);
    });

    test('مؤشّرٌ دون الرأس ⇒ يلزم سحب', () {
      expect(head.changedSince('medicines', 9), isTrue);
    });

    test('مؤشّرٌ عند الرأس أو فوقه ⇒ لا شيء', () {
      expect(head.changedSince('medicines', 10), isFalse);
      expect(head.changedSince('medicines', 11), isFalse);
    });

    test('نوعٌ لا ذكرَ له في السجلّ لم يتغيّر قطّ', () {
      expect(head.changedSince('stocks', 3), isFalse);
    });

    test('مؤشّرٌ دون حدّ الشذيب ⇒ تحميلٌ كامل', () {
      const pruned = SyncCursors(cursors: {'stocks': 50}, prunedThrough: 40);
      expect(pruned.changedSince('stocks', 30), isTrue,
          reason: 'ما فاته حُذف من السجلّ، فلا فرقَ يصل إليه');
      expect(pruned.changedSince('stocks', 45), isTrue);
      expect(pruned.changedSince('stocks', 50), isFalse);
    });
  });
}

/// ردٌّ واحد من `GET /Sync/{type}` كما يبنيه الخادم.
Map<String, dynamic> _reply({
  List<Map<String, dynamic>> modified = const [],
  List<String> deleted = const [],
  required int cursor,
  bool hasMore = false,
  bool resyncRequired = false,
}) =>
    {
      'modified': modified,
      'deleted': deleted,
      'cursor': cursor,
      'hasMore': hasMore,
      'resyncRequired': resyncRequired,
    };

/// عميلُ شبكةٍ يردّ ما أُعطي ويُسجّل ما سُئل.
class _FakeApi implements ApiClient {
  _FakeApi(this._replies);

  _FakeApi.failing() : _replies = const [], _fail = true;

  _FakeApi.repeating(Map<String, dynamic> reply)
      : _replies = const [],
        _repeat = reply;

  final List<Map<String, dynamic>> _replies;
  bool _fail = false;
  Map<String, dynamic>? _repeat;

  /// معاملاتُ كل طلبٍ وصل، بترتيبها.
  final List<Map<String, dynamic>> calls = [];

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) async {
    calls.add(queryParameters ?? const {});
    if (_fail) throw Exception('الشبكة');
    if (_repeat != null) return _repeat;
    if (calls.length > _replies.length) return _replies.last;
    return _replies[calls.length - 1];
  }

  @override
  Future<String> getRaw(String path, {Map<String, dynamic>? queryParameters}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> post(String path, {Object? data}) => throw UnimplementedError();

  @override
  Future<dynamic> put(String path, {Object? data}) => throw UnimplementedError();
  @override
  Future<dynamic> patch(String path, {Object? data}) =>
      throw UnimplementedError();


  @override
  Future<dynamic> delete(String path, {Object? data}) =>
      throw UnimplementedError();
}
