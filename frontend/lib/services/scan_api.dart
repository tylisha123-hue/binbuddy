import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/network/api_client.dart';
import '../models/scan_models.dart';

class ScanApi {
  ScanApi(this._dio);

  final Dio _dio;

  Future<ScanResult> scan({
    required Uint8List bytes,
    required String fileName,
    required String languageCode,
    String? hint,
  }) async {
    final form = FormData.fromMap({
      'image': MultipartFile.fromBytes(bytes, filename: fileName),
      'language_code': languageCode,
      if (hint != null && hint.trim().isNotEmpty) 'hint': hint.trim(),
    });
    final r = await _dio.post<Map<String, dynamic>>('/api/v1/scan', data: form);
    return ScanResult.fromJson(r.data!);
  }

  Future<void> report(String resultId, {String? stream, String? comment}) async {
    await _dio.post<void>('/api/v1/scan/$resultId/report', data: {
      if (stream != null) 'suggested_stream': stream,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
  }
}

final scanApiProvider = Provider<ScanApi>((ref) => ScanApi(ref.watch(dioProvider)));

class PickedImage {
  const PickedImage(this.bytes, this.name);

  final Uint8List bytes;
  final String name;
}

/// Camera / gallery access (replaceable in tests).
abstract class ImagePickerService {
  Future<PickedImage?> pick({required bool fromCamera});
}

class DeviceImagePicker implements ImagePickerService {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<PickedImage?> pick({required bool fromCamera}) async {
    final file = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600, // smaller upload; the server resizes again
      imageQuality: 85,
    );
    if (file == null) return null; // user cancelled
    return PickedImage(await file.readAsBytes(), file.name);
  }
}

final imagePickerProvider = Provider<ImagePickerService>((ref) => DeviceImagePicker());
