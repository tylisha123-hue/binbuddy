import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../models/backend_health.dart';

class HealthService {
  HealthService(this._dio);

  final Dio _dio;

  Future<BackendHealth> check() async {
    final response = await _dio.get<Map<String, dynamic>>('/health');
    return BackendHealth.fromJson(response.data ?? const {});
  }
}

final healthServiceProvider = Provider<HealthService>(
  (ref) => HealthService(ref.watch(dioProvider)),
);

/// Calls GET /health. Use `ref.invalidate(backendHealthProvider)` to re-check.
final backendHealthProvider = FutureProvider.autoDispose<BackendHealth>(
  (ref) => ref.watch(healthServiceProvider).check(),
);
