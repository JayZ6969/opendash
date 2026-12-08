import '../state/bundled_packs.dart';
import 'classic/classic_theme.dart';
import 'cockpit/cockpit_theme.dart';
import 'engine/theme_api.dart';
import 'pack/pack_theme.dart';

/// Every theme a rider can choose. Classic is first and is the fallback.
/// A theme whose host choices do not validate is refused here; the rest of
/// what it must meet is `test/conformance`.
///
/// Apex and the Motion themes are packs shipped inside OpenDash
/// (`BundledPacks`), under the ids they always had. One that does not read
/// or build is left out, and its id then resolves to Classic ([themeById]).
final List<DashSkin> themeRegistry = _checked([
  codeClassic,
  ...BundledPacks.themes(),
  const CockpitTheme(),
]);

/// Classic as code: what every theme falls back to, and what a pack over
/// Classic (`dash.base`) is drawn by.
const DashSkin codeClassic = ClassicTheme();

/// Theme packs the rider installed, after the registry's (`PackRegistry`).
final List<DashSkin> installedThemes = [];

/// The next version of an installed pack while the rider tries it, under
/// `<stored id>@next`: never in the picker, only on trial.
final List<DashSkin> stagedThemes = [];

/// Every theme there is: the registry's, then installed packs, then a
/// staged update on trial.
List<DashSkin> get allThemes => [...themeRegistry, ...installedThemes, ...stagedThemes];

/// The folder under `lib/themes` that holds a theme's own code: the Motion
/// themes share one, and every pack is drawn by `pack/`.
String themeFolder(DashSkin t) => t is PackTheme ? 'pack' : t.id;

DashSkin get classicTheme => themeRegistry.first;

/// The one place an id becomes a theme: the registry's, then installed
/// packs, then a staged update. An id nothing answers to is Classic.
DashSkin themeById(String id) => allThemes.firstWhere((t) => t.id == id, orElse: () => classicTheme);

List<DashSkin> _checked(List<DashSkin> themes) {
  final ids = <String>{};
  for (final t in themes) {
    final problems = t.host.validate();
    if (problems.isNotEmpty) throw StateError('theme ${t.id}: ${problems.join('; ')}');
    if (!ids.add(t.id)) throw StateError('theme ${t.id} registered twice');
    if (t.palettes.isEmpty) throw StateError('theme ${t.id} has no palette');
  }
  return themes;
}
