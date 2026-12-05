import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';

/// SPIKE (spike/overlay-engine): where the one engine is drawing. `overlay`
/// while Kotlin's `AppsOverlay` has lent it to a window over another app:
/// the root then builds only the Apps sheet, on transparent.
enum AppSurface { dash, overlay }

class AppSurfaceNotifier extends Notifier<AppSurface> {
  @override
  AppSurface build() => AppSurface.dash;

  void set(AppSurface surface) {
    if (state == surface) return;
    state = surface;
    logEvent('apps', 'surface', {'surface': surface.name});
  }
}

final appSurfaceProvider = NotifierProvider<AppSurfaceNotifier, AppSurface>(AppSurfaceNotifier.new);

const _channel = MethodChannel('in.abhijithvijayan.opendash.apps');

void installAppSurface(ProviderContainer container) {
  if (kIsWeb) return;
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'surface') {
      container.read(appSurfaceProvider.notifier).set(call.arguments == 'overlay' ? AppSurface.overlay : AppSurface.dash);
    }
    return null;
  });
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
