import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenPair {
  const TokenPair(this.accessToken, this.refreshToken);

  final String accessToken;
  final String refreshToken;
}

/// Where login tokens are kept. On phones: the encrypted Android Keystore.
abstract class TokenStorage {
  Future<TokenPair?> read();
  Future<void> save(TokenPair tokens);
  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  static const _access = 'access_token';
  static const _refresh = 'refresh_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<TokenPair?> read() async {
    try {
      final a = await _storage.read(key: _access);
      final r = await _storage.read(key: _refresh);
      return (a == null || r == null) ? null : TokenPair(a, r);
    } catch (_) {
      return null; // storage unavailable → behave as logged out
    }
  }

  @override
  Future<void> save(TokenPair tokens) async {
    try {
      await _storage.write(key: _access, value: tokens.accessToken);
      await _storage.write(key: _refresh, value: tokens.refreshToken);
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _access);
      await _storage.delete(key: _refresh);
    } catch (_) {}
  }
}

/// For tests.
class MemoryTokenStorage implements TokenStorage {
  TokenPair? tokens;

  @override
  Future<TokenPair?> read() async => tokens;

  @override
  Future<void> save(TokenPair t) async => tokens = t;

  @override
  Future<void> clear() async => tokens = null;
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());
