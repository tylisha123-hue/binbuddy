import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../models/collector_models.dart';

class CollectorApi {
  CollectorApi(this._dio);

  final Dio _dio;

  Future<List<City>> cities() async {
    final r = await _dio.get<List<dynamic>>('/api/v1/meta/cities');
    return [for (final c in r.data ?? const []) City.fromJson(c as Map<String, dynamic>)];
  }

  Future<List<CollectorMaterial>> materials({int? cityId}) async {
    final r = await _dio.get<List<dynamic>>('/api/v1/collector/materials',
        queryParameters: {if (cityId != null) 'city_id': cityId});
    return [for (final m in r.data ?? const []) CollectorMaterial.fromJson(m as Map<String, dynamic>)];
  }

  Future<Estimate> estimate({
    required String materialCode,
    required String quantityKg,
    required String qualityGrade,
    int? cityId,
  }) async {
    final r = await _dio.post<Map<String, dynamic>>('/api/v1/collector/estimate', data: {
      'material_code': materialCode,
      'quantity_kg': quantityKg,
      'quality_grade': qualityGrade,
      if (cityId != null) 'city_id': cityId,
    });
    return Estimate.fromJson(r.data!);
  }
}

final collectorApiProvider = Provider<CollectorApi>((ref) => CollectorApi(ref.watch(dioProvider)));
