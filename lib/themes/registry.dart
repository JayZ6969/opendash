import '../state/bundled_packs.dart';
import 'classic/classic_theme.dart';
import 'engine/theme_api.dart';
import 'pack/pack_theme.dart';

/// Every theme a rider can choose. Classic is first and is the fallback.
/// A theme whose host choices do not validate is refused here; the rest of
/// what it must meet is `test/conformance`.
///
/// Apex, the Motion themes and Cockpit are packs shipped inside OpenDash
/// (`BundledPacks`), under the ids they always had. One that does not read
/// or build is left out, and its id then resolves to Classic ([themeById]).
final List<DashSkin> themeRegistry = _checked([
  codeClassic,
  ...BundledPacks.themes(),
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
/// packs, then a staged update. An id nothing answers to is Classic. A
/// built-in theme whose newer gallery copy the rider kept answers with that
/// copy ([supersede]).
DashSkin themeById(String id) => allThemes.firstWhere((t) => t.id == id, orElse: () => classicTheme);

/// The bundled theme each kept gallery copy took the place of, by id; null
/// for one whose bundled pack did not build this run.
final Map<String, DashSkin?> _bundledBehind = {};

/// [copy], the gallery's newer version of a built-in theme the rider kept,
/// takes the bundled copy's place in the registry under the same id, so
/// every list and lookup draws it. Classic is never superseded. False when
/// it may not.
bool supersede(DashSkin copy) {
  if (copy.id == codeClassic.id || !BundledPacks.ids.contains(copy.id)) return false;
  if (copy.host.validate().isNotEmpty || copy.palettes.isEmpty) return false;
  final i = themeRegistry.indexWhere((t) => t.id == copy.id);
  if (i >= 0) {
    if (!_bundledBehind.containsKey(copy.id)) _bundledBehind[copy.id] = themeRegistry[i];
    themeRegistry[i] = copy;
    return true;
  }
  // Its bundled pack did not build: the copy goes where it would have been.
  _bundledBehind[copy.id] = null;
  final order = BundledPacks.ids.indexOf(copy.id);
  final at = themeRegistry.indexWhere((t) => BundledPacks.ids.indexOf(t.id) > order);
  themeRegistry.insert(at < 0 ? themeRegistry.length : at, copy);
  return true;
}

/// The bundled copy of [id] is drawn again.
void restoreBundled(String id) {
  if (!_bundledBehind.containsKey(id)) return;
  final bundled = _bundledBehind.remove(id);
  final i = themeRegistry.indexWhere((t) => t.id == id);
  if (i < 0) return;
  if (bundled == null) {
    themeRegistry.removeAt(i);
  } else {
    themeRegistry[i] = bundled;
  }
}

/// Whether [id] is drawn by a kept gallery copy now.
bool isSuperseded(String id) => _bundledBehind.containsKey(id);

/// Every built-in theme drawn by its bundled copy again.
void restoreAllBundled() {
  for (final id in [..._bundledBehind.keys]) {
    restoreBundled(id);
  }
}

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
