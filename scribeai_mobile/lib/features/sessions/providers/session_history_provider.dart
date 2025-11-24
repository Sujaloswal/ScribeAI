import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/recording_models.dart';
import '../../../core/services/session_service.dart';
import '../../auth/providers/auth_providers.dart';

final sessionServiceProvider = Provider<SessionService>((ref) {
  return SessionService(client: ref.watch(sharedHttpClientProvider));
});

final sessionHistoryProvider =
    FutureProvider.autoDispose<List<RecordingSession>>((ref) async {
  final service = ref.watch(sessionServiceProvider);
  return service.fetchRecentSessions();
});

