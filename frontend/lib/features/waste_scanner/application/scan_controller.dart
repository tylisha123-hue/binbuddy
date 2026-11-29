import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/scan_models.dart';
import '../../../providers/locale_provider.dart';
import '../../../services/scan_api.dart';

enum ScanError { network, aiUnavailable, invalidImage, rateLimited, unknown }

class ScanState {
  const ScanState({this.imageBytes, this.imageName, this.result, this.loading = false, this.error});

  final Uint8List? imageBytes;
  final String? imageName;
  final ScanResult? result;
  final bool loading;
  final ScanError? error;
}

class ScanController extends Notifier<ScanState> {
  @override
  ScanState build() => const ScanState();

  Future<void> pick({required bool fromCamera}) async {
    final picked = await ref.read(imagePickerProvider).pick(fromCamera: fromCamera);
    if (picked == null) return; // cancelled
    state = ScanState(imageBytes: picked.bytes, imageName: picked.name);
  }

  /// Sends the photo. [hint] = the user's description or a clarification answer.
  Future<void> analyze({String? hint}) async {
    final bytes = state.imageBytes;
    if (bytes == null || state.loading) return;
    state = ScanState(imageBytes: bytes, imageName: state.imageName, result: state.result, loading: true);
    try {
      final result = await ref.read(scanApiProvider).scan(
            bytes: bytes,
            fileName: state.imageName ?? 'photo.jpg',
            languageCode: ref.read(localeProvider).languageCode,
            hint: hint,
          );
      state = ScanState(imageBytes: bytes, imageName: state.imageName, result: result);
    } on DioException catch (e) {
      state = ScanState(imageBytes: bytes, imageName: state.imageName, result: state.result, error: _classify(e));
    }
  }

  Future<bool> report({String? stream, String? comment}) async {
    final id = state.result?.id;
    if (id == null) return false;
    try {
      await ref.read(scanApiProvider).report(id, stream: stream, comment: comment);
      return true;
    } on DioException {
      return false;
    }
  }

  void reset() => state = const ScanState();

  static ScanError _classify(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return ScanError.network;
      default:
        break;
    }
    return switch (e.response?.statusCode) {
      422 => ScanError.invalidImage,
      429 => ScanError.rateLimited,
      502 || 503 => ScanError.aiUnavailable,
      _ => ScanError.unknown,
    };
  }
}

final scanControllerProvider = NotifierProvider<ScanController, ScanState>(ScanController.new);
