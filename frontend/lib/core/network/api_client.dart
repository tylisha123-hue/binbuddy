import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/env.dart';
import '../../providers/auth_controller.dart';
import '../../services/auth/token_storage.dart';

/// Adds the login token to every request. When the server says the token
/// expired (401), it refreshes it once and repeats the request.
/// Guests (no token) are unaffected.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.storage,
    required this.refreshDio,
    required this.onSessionExpired,
  });

  final TokenStorage storage;
  final Dio refreshDio;
  final void Function() onSessionExpired;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final tokens = await storage.read();
    if (tokens != null) options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final retried = err.requestOptions.extra['auth_retried'] == true;
    if (err.response?.statusCode != 401 || retried) return handler.next(err);

    final tokens = await storage.read();
    if (tokens == null) return handler.next(err);

    final TokenPair fresh;
    try {
      final r = await refreshDio.post<Map<String, dynamic>>(
        '/api/v1/auth/refresh',
        data: {'refresh_token': tokens.refreshToken},
      );
      fresh = TokenPair(r.data!['access_token'] as String, r.data!['refresh_token'] as String);
      await storage.save(fresh);
    } catch (_) {
      // The login can no longer be renewed: continue as a guest.
      await storage.clear();
      onSessionExpired();
      return handler.next(err);
    }

    final options = err.requestOptions
      ..headers['Authorization'] = 'Bearer ${fresh.accessToken}'
      ..extra['auth_retried'] = true;
    try {
      handler.resolve(await refreshDio.fetch(options));
    } on DioException catch (e) {
      handler.next(e); // the repeated request failed for another reason
    }
  }
}

Dio _baseDio() => Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 60), // AI answers and image analysis can be slow
        headers: {'Accept': 'application/json'},
      ),
    );

/// Single shared Dio instance used by all feature APIs.
final dioProvider = Provider<Dio>((ref) {
  final dio = _baseDio();
  final refreshDio = _baseDio();
  dio.interceptors.add(AuthInterceptor(
    storage: ref.watch(tokenStorageProvider),
    refreshDio: refreshDio,
    onSessionExpired: () => ref.read(authControllerProvider.notifier).onSessionExpired(),
  ));
  ref.onDispose(() {
    dio.close();
    refreshDio.close();
  });
  return dio;
});
