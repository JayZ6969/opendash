import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';
import 'apps_sheet_state.dart';

/// Where the one engine is drawing. `overlay` while Kotlin's `AppsOverlay`
/// has lent it to a window over another app: the root then draws only the
/// Apps sheet, on transparent, and the dash is kept but not painted.
enum AppSurface { dash, overlay }

class AppSurfaceNotifier extends Notifier<AppSurface> {
  @override
  AppSurface build() => AppSurface.dash;

  void set(AppSurface surface, {String? reason}) {
    if (state == surface) return;
    state = surface;
    logEvent('apps', 'surface', {'surface': surface.name, 'reason': ?reason});
  }
}

final appSurfaceProvider = NotifierProvider<AppSurfaceNotifier, AppSurface>(AppSurfaceNotifier.new);

const _channel = MethodChannel('in.abhijithvijayan.opendash.apps');

/// Kotlin says where the engine draws, and why it took the sheet down when
/// it did so itself (a touch outside it, Android hiding app overlays, the
/// dashboard coming forward or going).
void installAppSurface(ProviderContainer container) {
  if (kIsWeb) return;
  _channel.setMethodCallHandler((call) async {
    if (call.method != 'surface') return null;
    final args = call.arguments;
    final name = args is Map ? args['surface'] : args;
    final reason = args is Map ? args['reason'] as String? : null;
    surfaceChanged(container, name == 'overlay' ? AppSurface.overlay : AppSurface.dash, reason: reason);
    return null;
  });
}

@visibleForTesting
void surfaceChanged(ProviderContainer container, AppSurface surface, {String? reason}) {
  container.read(appSurfaceProvider.notifier).set(surface, reason: reason);
  if (surface == AppSurface.dash && reason != null && reason != 'dart') {
    container.read(overlaySheetProvider.notifier).closedByKotlin(reason);
  }
}

Future<bool> openAppsOverlay() async {
  if (kIsWeb) return false;
  try {
    return await _channel.invokeMethod<bool>('open') ?? false;
  } on Object {
    return false;
  }
}

Future<bool> closeAppsOverlay() async {
  if (kIsWeb) return false;
  try {
    return await _channel.invokeMethod<bool>('close') ?? false;
  } on Object {
    return false;
  }
}

Future<void> appsOverlayFocusable(bool on) async {
  if (kIsWeb) return;
  try {
    await _channel.invokeMethod<void>('focusable', on);
  } on Object {
    return;
  }
}
