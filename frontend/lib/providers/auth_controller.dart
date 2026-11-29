import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_models.dart';
import '../services/auth/auth_api.dart';
import '../services/auth/token_storage.dart';
import 'locale_provider.dart';

enum AuthStatus { unknown, guest, loggedIn }

enum AuthError { wrongCredentials, emailTaken, invalidInput, network, unknown }

class AuthState {
  const AuthState({this.status = AuthStatus.unknown, this.user, this.busy = false, this.error});

  final AuthStatus status;
  final AppUser? user;
  final bool busy;
  final AuthError? error;

  bool get isLoggedIn => status == AuthStatus.loggedIn;
}

/// Login is optional: guests can use the app; logging in saves history and earns points.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthState();
  }

  TokenStorage get _storage => ref.read(tokenStorageProvider);
  AuthApi get _api => ref.read(authApiProvider);

  Future<void> _restore() async {
    final tokens = await _storage.read();
    if (tokens == null) {
      state = const AuthState(status: AuthStatus.guest);
      return;
    }
    try {
      final user = await _api.me(); // refreshes the token automatically if needed
      state = AuthState(status: AuthStatus.loggedIn, user: user);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.clear();
        state = const AuthState(status: AuthStatus.guest);
      } else {
        // Offline: keep the saved login; the screens will retry later.
        state = const AuthState(status: AuthStatus.guest);
      }
    }
  }

  Future<bool> login(String email, String password) =>
      _authenticate(() => _api.login(email.trim(), password));

  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
    required bool isCollector,
  }) =>
      _authenticate(() => _api.register(
            email: email.trim(),
            password: password,
            displayName: displayName.trim(),
            isCollector: isCollector,
            languageCode: ref.read(localeProvider).languageCode,
          ));

  Future<bool> _authenticate(Future<TokenPair> Function() call) async {
    state = AuthState(status: state.status, user: state.user, busy: true);
    try {
      final tokens = await call();
      await _storage.save(tokens);
      final user = await _api.me();
      state = AuthState(status: AuthStatus.loggedIn, user: user);
      return true;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      final error = switch (code) {
        401 => AuthError.wrongCredentials,
        409 => AuthError.emailTaken,
        422 => AuthError.invalidInput,
        null => AuthError.network,
        _ => AuthError.unknown,
      };
      state = AuthState(status: state.status, user: state.user, error: error);
      return false;
    }
  }

  Future<void> logout() async {
    final tokens = await _storage.read();
    if (tokens != null) await _api.logout(tokens.refreshToken);
    await _storage.clear();
    state = const AuthState(status: AuthStatus.guest);
  }

  Future<bool> deleteAccount() async {
    try {
      await _api.deleteAccount();
      await _storage.clear();
      state = const AuthState(status: AuthStatus.guest);
      return true;
    } on DioException {
      return false;
    }
  }

  /// Called by the network layer when the saved login can no longer be refreshed.
  void onSessionExpired() {
    if (state.isLoggedIn) state = const AuthState(status: AuthStatus.guest);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Points balance for the logged-in user (null for guests).
final pointsProvider = FutureProvider.autoDispose<PointsSummary?>((ref) async {
  final auth = ref.watch(authControllerProvider);
  if (!auth.isLoggedIn) return null;
  return ref.read(authApiProvider).points();
});
