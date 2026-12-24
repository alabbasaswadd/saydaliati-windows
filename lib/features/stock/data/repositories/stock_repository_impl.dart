import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/offline/cache/cache_freshness.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/features/stock/data/datasources/stock_local_data_source.dart';
import 'package:saydaliati/features/stock/data/datasources/stock_remote_data_source.dart';
import 'package:saydaliati/features/stock/data/dtos/stock_dto.dart';
import 'package:saydaliati/features/stock/data/mappers/stock_mapper.dart';
import 'package:saydaliati/features/stock/domain/entities/stock.dart';
import 'package:saydaliati/features/stock/domain/repositories/stock_repository.dart';

/// Cache-first stock: refresh from the server when online (and warm the local
/// cache); fall back to the on-device cache otherwise. Writes are online-only.
class StockRepositoryImpl implements StockRepository {
  const StockRepositoryImpl(this._remote, this._local);

  final StockRemoteDataSource _remote;
  final StockLocalDataSource _local;

  @override
  Future<Result<List<Stock>>> getStocks({int? limit, int? offset}) async {
    // الكاشُ طازج (كتبته مزامنةٌ أو سحبٌ كامل للتوّ ولم تعقبه كتابة):
    // يُقرأ محليًّا — كان الإبطالُ بعد كل مزامنة تفاضلية يسحب القائمةَ
    // كاملةً من الشبكة فيُلغي توفيرَها (أ2 في تدقيق 2026-12-24).
    if ((offset == null || offset == 0) &&
        limit == null &&
        CacheFreshness.isFresh(SyncEntityTypes.stocks)) {
      final cached = await _local.getAll();
      if (cached.isNotEmpty) {
        return Result.success(
            cached.map((m) => StockDto.fromJson(m).toEntity()).toList());
      }
    }
    try {
      // التحميل غير المُرقَّم يسحب كلَّ الدفعات صفحةً صفحة: السقف القديم
      // (100) كان يجعل كمياتِ POS وفرزَها خاطئةً فوق مئة دفعة، ويقلّص
      // كاشَ المزامنة الكامل إلى مئة صف عند أول إبطال.
      final unpaged = (offset == null || offset == 0) && limit == null;
      final raw = unpaged
          ? await _remote.listAll()
          : await _remote.list(limit: limit, offset: offset);
      // رجوعٌ ناجح (200) بقائمة فارغة بتحميل غير مُرقَّم ليس بالضرورة أن
      // المخزون فُرِّغ فعلاً — غالباً عطل مؤقت بالتوكن أو الخادم. لا يُستبدَل
      // به الكاش المحلي الصحيح إلا أن يكن فارغاً أصلاً، وإلا امتُحي مخزونٌ
      // سليم وتُعاد قائمة فارغة بدلاً من الكاش الصحيح.
      if (unpaged && raw.isEmpty) {
        final cached = await _local.getAll();
        if (cached.isNotEmpty) {
          return Result.success(
              cached.map((m) => StockDto.fromJson(m).toEntity()).toList());
        }
      }
      // Warm the whole cache only on an unpaged load, so paging can't wipe it.
      if (unpaged) {
        await _local.replaceAll(raw);
        CacheFreshness.stamp(SyncEntityTypes.stocks);
      }
      return Result.success(
          raw.map((m) => StockDto.fromJson(m).toEntity()).toList());
    } catch (error) {
      final cached = await _local.getAll();
      if (cached.isNotEmpty) {
        return Result.success(
            cached.map((m) => StockDto.fromJson(m).toEntity()).toList());
      }
      return Result.failure(mapExceptionToFailure(error));
    }
  }

  @override
  Future<Result<void>> create(CreateStockInput input) => _guard(
        () => _remote.create(input.toJson()),
      );

  @override
  Future<Result<void>> update(String id, UpdateStockInput input) =>
      _guard(() => _remote.update(id, input.toJson()));

  @override
  Future<Result<void>> delete(String id) => _guard(() => _remote.delete(id));

  @override
  Future<Result<void>> setExpiry(String id, DateTime? expiry) =>
      _guard(() => _remote.setExpiry(id, expiry));

  Future<Result<void>> _guard(Future<void> Function() action) async {
    try {
      await action();
      return const Result.success(null);
    } catch (error) {
      return Result.failure(mapExceptionToFailure(error));
    }
  }
}
