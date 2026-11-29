import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../themes/engine/theme_api.dart';
import '../themes/registry.dart';

/// The theme on screen. Classic until the rider chooses another.
final activeSkinProvider = Provider<DashSkin>((ref) => classicTheme);
