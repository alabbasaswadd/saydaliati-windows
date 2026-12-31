import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/interceptors/auth_interceptor.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/core/session/session_state.dart';
import 'package:saydaliati/core/sync/delta_sync_service.dart';
import 'package:saydaliati/core/sync/live_sync_controller.dart';
import 'package:saydaliati/core/sync/sync_models.dart';
import 'package:saydaliati/core/sync/sync_providers.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';

/// تغيّرت الباقةُ في الخادم: متى يعرف التطبيقُ المفتوح؟

class _Session extends SessionController {
  _Session(this.token);

  final Future<String?> token;

  @override
  Future<SessionState> build() async => const SessionState.unauthenticated();

  @override
  Future<String?> awaitToken() => token;
}

class _NoDelta extends Fake implements DeltaSyncService {
  @override
  Future<SyncCursors?> fetchCursors() async => null;
}

class _Refuses implements HttpClientAdapter {
  _Refuses(this.key);

  final String key;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(
        jsonEncode({
          'errors': {
            key: ['x']
          }
        }),
        422,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        },
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  // يمنع أيَّ اتصالٍ حقيقي.
  TestWidgetsFlutterBinding.ensureInitialized();

  late int reads;
  ProviderContainer container(Future<String?> token) {
    reads = 0;
    final c = ProviderContainer(overrides: [
      sessionControllerProvider.overrideWith(() => _Session(token)),
      effectiveOnlineProvider.overrideWithValue(true),
      currentTenantKeyProvider.overrideWithValue('tenant'),
      deltaSyncServiceProvider.overrideWithValue(_NoDelta()),
      currentUserProvider.overrideWith((ref) async {
        reads++;
        return {'features': <String, dynamic>{}};
      }),
    ]);
    addTearDown(c.dispose);
    c.listen(currentUserProvider, (_, _) {});
    return c;
  }

  test('العودةُ من الخلفية تعيد قراءةَ الباقة، مخنوقةً', () async {
    addTearDown(
        () => LiveSyncController.accountGap = const Duration(minutes: 1));
    // توكنٌ لا يصل: القناةُ لا تتّصل بشيء.
    final c = container(Completer<String?>().future);
    final sync = c.read(liveSyncControllerProvider.notifier);
    await pumpEventQueue();
    expect(reads, 1);

    unawaited(sync.resume());
    await pumpEventQueue();
    expect(reads, 1, reason: 'فُتح التطبيقُ للتوّ');

    LiveSyncController.accountGap = Duration.zero;
    unawaited(sync.resume());
    await pumpEventQueue();
    expect(reads, 2);
  });

  for (final (key, expected) in [('Entitlement', 2), ('Error', 1)]) {
    test('رفضُ 422 بمفتاح $key', () async {
      final c = container(Future.value('t'));
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost'))
        ..httpClientAdapter = _Refuses(key)
        ..interceptors.add(c.read(Provider(AuthInterceptor.new)));
      await pumpEventQueue();

      // رفضان معاً: قراءةٌ واحدة لا اثنتان.
      for (var i = 0; i < 2; i++) {
        await expectLater(dio.get<Object?>('/x'), throwsA(isA<DioException>()));
      }
      await pumpEventQueue();
      expect(reads, expected);
    });
  }
}
