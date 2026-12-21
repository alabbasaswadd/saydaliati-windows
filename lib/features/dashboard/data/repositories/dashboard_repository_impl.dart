import 'dart:async';

import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/features/dashboard/data/datasources/dashboard_local_cache.dart';
import 'package:saydaliati/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:saydaliati/features/dashboard/data/dtos/dashboard_dto.dart';
import 'package:saydaliati/features/dashboard/data/mappers/dashboard_mapper.dart';
import 'package:saydaliati/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:saydaliati/features/dashboard/domain/repositories/dashboard_repository.dart';

/// The only place data-layer exceptions become a domain [Failure]: the remote
/// source throws `AppException`, and this catch maps it so nothing infrastructural
/// leaks past the boundary. The presentation layer only ever sees `Result`.
class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl(this._remote, {this.cache});

  final DashboardRemoteDataSource _remote;

  /// آخر لقطةٍ ناجحة — تُعرَض حين لا يُجيب الخادم بدل شاشة خطأ.
  final DashboardLocalCache? cache;

  @override
  Future<Result<DashboardSummary>> getDashboard() async {
    try {
      final json = await _remote.getDashboardJson();
      final summary = DashboardDto.fromJson(json).toEntity();
      // الحفظ لا يؤخّر العرض ولا يُفشله.
      unawaited(cache?.save(json).catchError((_) {}));
      return Result.success(summary);
    } catch (error) {
      final cached = await cache?.load().catchError((_) => null);
      if (cached != null) {
        try {
          return Result.success(DashboardDto.fromJson(cached).toEntity());
        } catch (_) {/* لقطةٌ لا تُقرأ (تغيّر شكل الردّ) — يُعرَض الخطأ */}
      }
      return Result.failure(mapExceptionToFailure(error));
    }
  }

  @override
  Future<Result<DashboardProfit>> getProfit(String period) async {
    try {
      final dto = await _remote.getProfit(period);
      return Result.success(dto.toEntity());
    } catch (error) {
      return Result.failure(mapExceptionToFailure(error));
    }
  }
}
