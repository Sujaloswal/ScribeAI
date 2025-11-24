import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/auth_models.dart';
import '../../../core/network/scribe_http_client.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/app_config.dart';

// Shared HTTP client with cookie store
final sharedHttpClientProvider = Provider<ScribeHttpClient>((ref) {
  return ScribeHttpClient(baseUrl: AppConfig.apiBaseUrl);
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(client: ref.watch(sharedHttpClientProvider));
});

final sessionProvider = StateNotifierProvider<SessionController, AsyncValue<ScribeUser?>>(
  (ref) => SessionController(ref.watch(authServiceProvider)),
);

class SessionController extends StateNotifier<AsyncValue<ScribeUser?>> {
  SessionController(this._service) : super(const AsyncValue.loading()) {
    loadSession();
  }

  final AuthService _service;

  Future<void> loadSession() async {
    try {
      print('[SessionController] Loading session...');
      final user = await _service.getSession();
      print('[SessionController] Session loaded: ${user?.email ?? 'null'}');
      state = AsyncValue.data(user);
    } catch (err, stack) {
      print('[SessionController] Session load error: $err');
      // On error, assume no session (not logged in)
      state = const AsyncValue.data(null);
    }
  }

  Future<void> signIn(String email, String password) async {
    print('[SessionController] Sign in started');
    state = const AsyncValue.loading();
    try {
      final user = await _service.signIn(email: email, password: password);
      print('[SessionController] Sign in successful, user: ${user.email}');
      state = AsyncValue.data(user);
      print('[SessionController] State updated to: ${state.value?.email}');
    } catch (err, stack) {
      print('[SessionController] Sign in error: $err');
      state = AsyncValue.error(err, stack);
      rethrow;
    }
  }

  Future<void> signUp(String name, String email, String password) async {
    print('[SessionController] Sign up started');
    state = const AsyncValue.loading();
    try {
      final user =
          await _service.signUp(name: name, email: email, password: password);
      print('[SessionController] Sign up successful, user: ${user.email}');
      state = AsyncValue.data(user);
      print('[SessionController] State updated to: ${state.value?.email}');
    } catch (err, stack) {
      print('[SessionController] Sign up error: $err');
      state = AsyncValue.error(err, stack);
      rethrow;
    }
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    try {
      await _service.signOut();
      state = const AsyncValue.data(null);
    } catch (err, stack) {
      state = AsyncValue.error(err, stack);
    }
  }
}

