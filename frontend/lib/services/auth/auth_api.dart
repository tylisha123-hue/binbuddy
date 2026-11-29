import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/env.dart';
import '../../core/network/api_client.dart';
import '../../models/user_models.dart';
import 'token_storage.dart';

/// Login / register use a plain Dio (no auth interceptor) to avoid refresh loops.
class AuthApi {
  AuthApi(this._plain, this._authed);

  final Dio _plain;
  final Dio _authed;

  TokenPair _tokens(Map<String, dynamic>? data) =>
      TokenPair(data!['access_token'] as String, data['refresh_token'] as String);

  Future<TokenPair> login(String email, String password) async {
    final r = await _plain.post<Map<String, dynamic>>('/api/v1/auth/login',
        data: {'email': email, 'password': password});
    return _tokens(r.data);
  }

  Future<TokenPair> register({
    required String email,
    required String password,
    required String displayName,
    required bool isCollector,
    required String languageCode,
  }) async {
    final r = await _plain.post<Map<String, dynamic>>('/api/v1/auth/register', data: {
      'email': email,
      'password': password,
      'display_name': displayName,
      'role': isCollector ? 'collector' : 'user',
      'language_code': languageCode,
    });
    return _tokens(r.data);
  }

  Future<void> logout(String refreshToken) async {
    try {
      await _plain.post<void>('/api/v1/auth/logout', data: {'refresh_token': refreshToken});
    } catch (_) {} // logging out locally is what matters
  }

  Future<AppUser> me() async {
    final r = await _authed.get<Map<String, dynamic>>('/api/v1/users/me');
    return AppUser.fromJson(r.data!);
  }

  Future<PointsSummary> points() async {
    final r = await _authed.get<Map<String, dynamic>>('/api/v1/users/me/points');
    return PointsSummary.fromJson(r.data!);
  }

  Future<void> deleteAccount() => _authed.delete<void>('/api/v1/users/me');
}

Dio plainDio() => Dio(BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ));

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(plainDio(), ref.watch(dioProvider)));
