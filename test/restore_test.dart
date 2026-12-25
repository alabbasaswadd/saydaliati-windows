import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/offline/cache/json_entity_cache.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/core/sync/delta_sync_service.dart';
import 'package:saydaliati/core/sync/full_pull.dart';
import 'package:saydaliati/core/sync/restore_service.dart';
import 'package:saydaliati/core/sync/sync_cursor_store.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';

/// إعادةُ تخزين البيانات: النوعُ يُنزَّل كاملاً ويحلّ محلَّ النسخة المحلّية.
///
/// والمختبَرُ هنا قواعدُ السلامة التي بُنيت عليها: لا يُمحى شيءٌ قبل أن يصل
/// بديلُه، وردٌّ فارغ لا يُفرِّغ صيدلية، والمؤشّرُ بعدها يُقرأ من رأسٍ أُخذ
/// قبل السحب لا بعده.
void main() {
  late AppDatabase db;
  late SyncCursorStore cursors;
  late RestoreStampStore stamps;
  late EntityCache<Map<String, dynamic>> cache;

  const type = SyncEntityTypes.medicines;
  const tenant = 't1';

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    cursors = SyncCursorStore(db: db, tenantId: tenant);
    stamps = RestoreStampStore(db: db, tenantId: tenant);
    cache = jsonEntityCache(db: db, tenantId: tenant, entityType: type);
  });

  tearDown(() => db.close());

  RestoreService serviceWith({
    required FullPull pull,
    Map<String, int> head = const {},
    bool headAvailable = true,
    Map<String, Future<int> Function()> custom = const {},
  }) => RestoreService(
    caches: {type: cache},
    pulls: {type: pull},
    custom: custom,
    cursors: cursors,
    stamps: stamps,
    delta: DeltaSyncService(
      api: _CursorApi(head: head, available: headAvailable),
      cursors: cursors,
      caches: {type: cache},
    ),
  );

  Future<List<String>> cachedIds() async =>
      (await cache.getAll()).map((m) => m['id'].toString()).toList()..sort();

  test('تُنزَّل النسخةُ كاملةً وتحلّ محلّ القديمة، ويُختَم الوقت', () async {
    await cache.replaceAll([
      {'id': 'old1'},
      {'id': 'old2'},
    ]);

    final outcome = await serviceWith(
      pull: () async => [
        {'id': 'a'},
        {'id': 'b'},
        {'id': 'c'},
      ],
    ).restore(type);

    expect(outcome.ok, isTrue);
    expect(outcome.rows, 3);
    expect(await cachedIds(), [
      'a',
      'b',
      'c',
    ], reason: 'الاستبدالُ كامل: صفوفُ النسخة القديمة لا تبقى تحت الجديدة');
    expect(await stamps.read(type), isNotNull);
  });

  test('ردٌّ فارغ على نسخةٍ عامرة لا يُفرّغها ولا يُختَم', () async {
    await cache.replaceAll([
      {'id': 'a'},
    ]);

    final outcome = await serviceWith(pull: () async => []).restore(type);

    expect(outcome.result, RestoreResult.serverEmpty);
    expect(await cachedIds(), ['a']);
    expect(
      await stamps.read(type),
      isNull,
      reason: 'ما لم يُعَد تخزينُه لا يُعرض عليه وقتُ إعادةِ تخزين',
    );
  });

  test('نسخةٌ فارغة أصلاً تقبل الرّدَّ الفارغ', () async {
    final outcome = await serviceWith(pull: () async => []).restore(type);

    expect(outcome.ok, isTrue);
    expect(outcome.rows, 0);
  });

  test('عطلُ الشبكة لا يمسّ النسخة المحلّية', () async {
    await cache.replaceAll([
      {'id': 'a'},
    ]);

    final outcome = await serviceWith(
      pull: () async => throw Exception('لا شبكة'),
    ).restore(type);

    expect(outcome.result, RestoreResult.failed);
    expect(await cachedIds(), ['a']);
    expect(await stamps.read(type), isNull);
  });

  test('المؤشّر بعدها رأسُ الخادم — فلا يُعاد سحبُ ما نزل للتوّ', () async {
    await cursors.write(type, 3);

    await serviceWith(
      pull: () async => [
        {'id': 'a'},
      ],
      head: {type: 42},
    ).restore(type);

    expect(await cursors.read(type), 42);
  });

  test('تعذّر فحصُ المؤشّرات ⇒ يُمحى المؤشّر، ولا يُكتب صفراً', () async {
    await cursors.write(type, 3);

    await serviceWith(
      pull: () async => [
        {'id': 'a'},
      ],
      headAvailable: false,
    ).restore(type);

    expect(
      await cursors.read(type),
      isNull,
      reason: 'الغيابُ «لم أزامن قطّ» فيلزم تحميلٌ كامل؛ والصفرُ مؤشّرٌ صحيح',
    );
  });

  test('نوعٌ لا يُعرف لا يُعيد نجاحاً كاذباً', () async {
    final outcome = await serviceWith(pull: () async => [])
        .restore('something-else');

    expect(outcome.result, RestoreResult.failed);
  });

  test('نوعٌ له طريقُه الخاصّ يمرّ به، ويُختَم مثلَه', () async {
    var ran = false;
    final outcome = await serviceWith(
      pull: () async => [],
      custom: {
        SyncEntityTypes.catalog: () async {
          ran = true;
          return 7;
        },
      },
    ).restore(SyncEntityTypes.catalog);

    expect(ran, isTrue);
    expect(outcome.rows, 7);
    expect(await stamps.read(SyncEntityTypes.catalog), isNotNull);
  });

  group('pullAllPages', () {
    test('يُتابع ما دامت الصفحةُ ممتلئة، ويقف عند أقصرَ منها', () async {
      final requested = <int>[];
      final rows = await pullAllPages((limit, offset) async {
        requested.add(offset);
        if (offset >= 4) return [];
        return [
          {'id': 'a$offset'},
          {'id': 'b$offset'},
        ];
      }, limit: 2);

      expect(requested, [0, 2, 4]);
      expect(rows.length, 4);
    });

    test('صفٌّ تكرّر بين صفحتين لا يُدرَج مرّتين', () async {
      final rows = await pullAllPages(
        (limit, offset) async => offset == 0
            ? [
                {'id': 'a'},
                {'id': 'b'},
              ]
            : [
                {'id': 'b', 'v': 2},
              ],
        limit: 2,
      );

      expect(rows.length, 2);
      expect(
        rows.firstWhere((r) => r['id'] == 'b')['v'],
        2,
        reason: 'آخرُ نسخةٍ وصلت هي التي تبقى',
      );
    });

    test('نقطةٌ تتجاهل `offset` لا تُستدرَج إلى مئةِ طلب', () async {
      var calls = 0;
      final rows = await pullAllPages((limit, offset) async {
        calls++;
        return [
          {'id': 'a'},
          {'id': 'b'},
        ];
      }, limit: 2);

      expect(calls, 2, reason: 'طلبٌ يكشف التكرار، ثم يُوقَف');
      expect(rows.length, 2);
    });

    test('صفحةٌ أولى أقصرُ من الحدّ ⇒ طلبٌ واحد', () async {
      var calls = 0;
      await pullAllPages((limit, offset) async {
        calls++;
        return [
          {'id': 'a'},
        ];
      }, limit: 10);

      expect(calls, 1);
    });
  });
}

/// خادمُ `/Sync/cursor` وحده — إعادةُ التخزين لا تسأله غيرَه.
class _CursorApi implements ApiClient {
  _CursorApi({required this.head, required this.available});

  final Map<String, int> head;
  final bool available;

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    if (!available) throw Exception('خادمٌ لا يعرف الفحص');
    return {'cursors': head, 'prunedThrough': 0};
  }

  @override
  Future<String> getRaw(String path, {Map<String, dynamic>? queryParameters}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> post(String path, {Object? data}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> patch(String path, {Object? data}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> put(String path, {Object? data}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> delete(String path, {Object? data}) =>
      throw UnimplementedError();
}
