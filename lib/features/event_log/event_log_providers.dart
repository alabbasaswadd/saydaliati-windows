import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/errors/exceptions.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/features/event_log/event_log.dart';

/// سجل الأحداث يُقرأ من الخادم دائماً: للمراجعة، ولا يُخزَّن على الجهاز.
class EventLogApi {
  const EventLogApi(this._api);

  final ApiClient _api;

  Future<EventLogPageData> page(EventLogFilter filter,
      {required int page, required int pageSize}) async {
    try {
      final raw = await _api.get(ApiEndpoints.eventLog,
          queryParameters: filter.toQuery(page: page, pageSize: pageSize));
      return EventLogPageData.fromJson(raw as Map<String, dynamic>);
    } on AppException catch (error) {
      throw mapExceptionToFailure(error);
    }
  }

  Future<EventLogDetails> details(String id) async {
    try {
      final raw = await _api.get(ApiEndpoints.eventLogById(id));
      return EventLogDetails.fromJson(raw as Map<String, dynamic>);
    } on AppException catch (error) {
      throw mapExceptionToFailure(error);
    }
  }
}

final eventLogApiProvider =
    Provider<EventLogApi>((ref) => EventLogApi(ref.watch(apiClientProvider)));

/// الرفضُ (باقة أو صلاحية) لا يتغيّر بالإعادة، فلا إعادةَ تلقائية.
Duration? _noRetry(int _, Object _) => null;

final eventLogDetailsProvider =
    FutureProvider.autoDispose.family<EventLogDetails, String>(
  (ref, id) => ref.watch(eventLogApiProvider).details(id),
  retry: _noRetry,
);

/// صفحةٌ من السجل: الفلترُ ورقمُ الصفحة.
typedef EventLogRequest = ({EventLogFilter filter, int page});

const int kEventLogPageSize = 100;

final eventLogPageProvider =
    FutureProvider.autoDispose.family<EventLogPageData, EventLogRequest>(
  (ref, request) => ref.watch(eventLogApiProvider).page(request.filter,
      page: request.page, pageSize: kEventLogPageSize),
  retry: _noRetry,
);
