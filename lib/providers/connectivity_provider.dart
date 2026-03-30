import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/connectivity_service.dart';

final connectivityProvider =
    StreamProvider<bool>((ref) async* {
  final service = ConnectivityService();
  yield service.isOnline;
  await for (final isOnline in service.onConnectivityChanged) {
    yield isOnline;
  }
});

final isOnlineProvider = Provider<bool>((ref) {
  return ref.watch(connectivityProvider).whenOrNull(data: (v) => v) ?? true;
});
