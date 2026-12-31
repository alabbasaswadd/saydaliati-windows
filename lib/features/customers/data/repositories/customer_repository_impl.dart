import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/offline/cache/cache_freshness.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/features/customers/data/datasources/customer_local_data_source.dart';
import 'package:saydaliati/features/customers/data/datasources/customer_remote_data_source.dart';
import 'package:saydaliati/features/customers/data/dtos/customer_dto.dart';
import 'package:saydaliati/features/customers/data/mappers/customer_mapper.dart';
import 'package:saydaliati/features/customers/domain/entities/customer.dart';
import 'package:saydaliati/features/customers/domain/repositories/customer_repository.dart';

/// Cache-first customers: refresh from the server when online (and warm the
/// local cache); fall back to the on-device cache otherwise. Writes are
/// online-only.
class CustomerRepositoryImpl implements CustomerRepository {
  const CustomerRepositoryImpl(this._remote, this._local);

  final CustomerRemoteDataSource _remote;
  final CustomerLocalDataSource _local;

  @override
  Future<Result<List<Customer>>> getCustomers() async {
    // الكاشُ طازج (كتبته مزامنةٌ أو سحبٌ كامل للتوّ ولم تعقبه كتابة):
    // يُقرأ محليًّا — كان الإبطالُ بعد كل مزامنة تفاضلية يسحب القائمةَ
    // كاملةً من الشبكة فيُلغي توفيرَها (أ2 في تدقيق 2026-12-24).
    if (CacheFreshness.isFresh(SyncEntityTypes.customers)) {
      final cached = await _local.getAll();
      if (cached.isNotEmpty) {
        return Result.success(
            cached.map((m) => CustomerDto.fromJson(m).toEntity()).toList());
      }
    }
    try {
      final raw = await _remote.listAll();
      // رجوعٌ ناجح (200) بقائمة فارغة غالباً عطل مؤقت بالتوكن أو الخادم، لا
      // قائمة عملاء فُرِّغت فعلاً — فلا يُستبدَل به الكاش الصحيح إلا أن يكن
      // فارغاً أصلاً.
      if (raw.isEmpty) {
        final cached = await _local.getAll();
        if (cached.isNotEmpty) {
          return Result.success(
              cached.map((m) => CustomerDto.fromJson(m).toEntity()).toList());
        }
      }
      await _local.replaceAll(raw);
      CacheFreshness.stamp(SyncEntityTypes.customers);
      return Result.success(
          raw.map((m) => CustomerDto.fromJson(m).toEntity()).toList());
    } catch (error) {
      final cached = await _local.getAll();
      if (cached.isNotEmpty) {
        return Result.success(
            cached.map((m) => CustomerDto.fromJson(m).toEntity()).toList());
      }
      return Result.failure(mapExceptionToFailure(error));
    }
  }

  @override
  Future<Result<Customer>> create({
    required String firstName,
    String lastName = '',
    String phone = '',
    String address = '',
  }) =>
      _guard(() async {
        final body = {
          'firstName': firstName,
          'lastName': lastName,
          'phone': phone,
          'address': address,
        };
        final id = await _remote.create(body);
        // كتابةٌ موضعية (أ11): الصفُّ يُركَّب محليًّا بالمعرّف العائد —
        // الإبطالُ التالي يقرأ الكاشَ ومعه الصفُّ الجديد، لا إعادةَ تنزيل
        // القائمة كلِّها من أجل صفٍّ واحد. الختمُ بعد الكتابة فيَغلِب
        // إسقاطَ المعترض.
        if (id.isNotEmpty) {
          await _local.upsert({'id': id, ...body});
          CacheFreshness.stamp(SyncEntityTypes.customers);
        }
        return CustomerDto.fromJson({'id': id, ...body}).toEntity();
      });

  @override
  Future<Result<void>> update({
    required String id,
    required String firstName,
    String lastName = '',
    String phone = '',
    String address = '',
  }) =>
      _guard(() async {
        final body = {
          'firstName': firstName,
          'lastName': lastName,
          'phone': phone,
          'address': address,
        };
        await _remote.update(id, body);
        await _local.upsert({'id': id, ...body});
        CacheFreshness.stamp(SyncEntityTypes.customers);
      });

  @override
  Future<Result<void>> delete(String id) => _guard(() async {
        await _remote.delete(id);
        await _local.removeById(id);
        CacheFreshness.stamp(SyncEntityTypes.customers);
      });

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Result.success(await action());
    } catch (error) {
      return Result.failure(mapExceptionToFailure(error));
    }
  }
}
