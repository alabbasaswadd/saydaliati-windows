import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/network/api_envelope.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';

/// Attaches the bearer token to every request and reacts to 401/403s.
///
/// * **onRequest** — reads the in-memory token from [SessionController] and adds
///   `Authorization: Bearer <token>` when present. Anonymous endpoints simply
///   have no token, so nothing is added.
/// * **onError** — a **401 is the auth contract's signal** that the token is
///   invalid/expired, so the session is cleared (→ router sends the user to
///   login). A **403** means the token is valid but the *role's permissions*
///   don't allow this action — permissions may have changed server-side since
///   login (e.g. an admin edited the role), so instead of ending the session
///   we just invalidate [currentUserProvider] to pick up the latest
///   role/permissions on the next read.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._ref);

  final Ref _ref;

  DateTime? _planRefreshedAt;

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    // Await the real token: on a cold start the UI gate proceeds before the
    // token finishes loading from secure storage, so reading it synchronously
    // could miss it. Once loaded this resolves instantly.
    final token =
        await _ref.read(sessionControllerProvider.notifier).awaitToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Only treat a 401 as "the session is invalid" when the request actually
    // carried our bearer token. Anonymous requests (e.g. a background catalog
    // pull that fired before login) naturally get 401 from authed endpoints and
    // must NOT clear a freshly-created session — that caused a log-in-then-out loop.
    final sentToken =
        err.requestOptions.headers.containsKey('Authorization');
    final status = err.response?.statusCode;
    if (status == 401 && sentToken) {
      // Fire-and-forget: clearing persisted secrets is async, but the error must
      // continue to propagate to the caller as an UnauthorizedException.
      unawaited(_ref.read(sessionControllerProvider.notifier).clear());
    } else if (status == 403 && sentToken) {
      // Session stays alive — only the cached role/permissions are stale.
      //
      // Deferred to a microtask: this `_ref` belongs to `dioProvider`, and
      // `currentUserProvider` is a *transitive dependent* of `dioProvider`
      // (dioProvider → apiClientProvider → authRemoteDataSourceProvider →
      // currentUserProvider). Invalidating it synchronously from inside this
      // interceptor — itself running as part of dioProvider's own request
      // pipeline — trips Riverpod's debug-mode circular-dependency guard
      // (`CircularDependencyError: currentUserProvider`), which then surfaces
      // to the caller as a generic "DioException [unknown]" instead of the
      // real 403 — turning a correct "no permission" rejection (e.g. saving a
      // setting or an expense without the right role) into a confusing
      // network-error toast. Scheduling the invalidate for the next microtask
      // runs it outside that request's dependency-resolution frame.
      scheduleMicrotask(() => _ref.invalidate(currentUserProvider));
    }
    // رفضٌ لحدٍّ في الباقة: ما يحفظه التطبيقُ عنها قديم. مخنوقٌ لأن الرفضَ قد
    // يأتي من عشراتِ الطلبات معاً، وإعادةُ القراءة تعيد بناءَ شاشاتٍ تطلب ثانيةً.
    if (sentToken &&
        err.response?.statusCode == 422 &&
        ApiEnvelope.from(err.response?.data).errors.containsKey('Entitlement')) {
      final now = DateTime.now();
      final last = _planRefreshedAt;
      if (last == null || now.difference(last) > const Duration(seconds: 30)) {
        _planRefreshedAt = now;
        scheduleMicrotask(() => _ref.invalidate(currentUserProvider));
      }
    }
    handler.next(err);
  }
}
