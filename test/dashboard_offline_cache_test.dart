import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/features/dashboard/data/datasources/dashboard_local_cache.dart';
import 'package:saydaliati/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:saydaliati/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api implements ApiClient {
  bool online = true;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) {
    if (!online) throw Exception('offline');
    return Future.value({'salesToday': 12500, 'salesInvoicesToday': 7});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('offline shows the last snapshot, scoped to the account', () async {
    final api = _Api();
    final repo = DashboardRepositoryImpl(DashboardRemoteDataSource(api),
        cache: const DashboardLocalCache('pharmacy-A'));

    final first = await repo.getDashboard();
    expect(first.fold((s) => s.salesInvoicesToday, (_) => -1), 7);
    await Future<void>.delayed(Duration.zero); // الحفظ غير منتظَر

    api.online = false;
    final offline = await repo.getDashboard();
    expect(offline.fold((s) => s.salesToday, (_) => -1), 12500);

    // حسابٌ آخر على الجهاز نفسه لا يرى لقطة الأول.
    final other = DashboardRepositoryImpl(DashboardRemoteDataSource(api),
        cache: const DashboardLocalCache('pharmacy-B'));
    final r = await other.getDashboard();
    expect(r.fold((_) => 'data', (_) => 'failure'), 'failure');
  });
}
