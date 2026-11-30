import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/platform_provider.dart';
import 'active_theme.dart';

/// Tells the Android watchdog every second that the UI answers, and which
/// theme is on screen. Runs on the UI isolate, so it stops when the UI does.
final uiAliveProvider = Provider<void>((ref) {
  final platform = ref.read(platformServiceProvider);
  final timer = Timer.periodic(const Duration(seconds: 1), (_) => platform.uiAlive(ref.read(activeSkinProvider).id));
  ref.onDispose(timer.cancel);
});
