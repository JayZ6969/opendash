import 'package:flutter/widgets.dart' show Alignment, CustomPainter, Rect;

import '../theme/pack_colors.dart';
import '../theme_pack/pack_format.dart';
import '../themes/engine/theme_api.dart';
import '../themes/pack/pack_theme.dart';
import '../themes/registry.dart';
import 'bundled_packs.dart';
import 'cockpit_carry.dart';
import 'pack_store.dart';

/// Turns installed packs into themes, and keeps `installedThemes` in step.
abstract final class PackRegistry {
  /// Before anything reads a theme: every installed pack that is not set
  /// aside and whose files still match joins the themes.
  ///
  /// It runs before the first frame of a HOME launcher, so nothing here may
  /// stop it: a pack that cannot be read, or that throws, is left out, and
  /// the files are held to their sizes only. `PackInbox.recheck` verifies
  /// every byte once the dash is up, off the UI thread.
  static void atBoot({PackStore? store}) {
    clear();
    try {
      store ??= PackStore.atBoot();
      if (store == null) return;
      store.tidy();
      // A trial does not outlive the run it was started in.
      store.discard();
      for (final e in store.index()) {
        if (e.setAside) continue;
        try {
          if (load(store, e, verify: false) case final t?) add(t);
        } catch (_) {
          // Left out; the recheck sets it aside and says why.
        }
      }
    } catch (_) {
      // No packs this run rather than no dashboard.
    }
  }

  /// The id a staged update of [storedId] is tried under.
  static String nextId(String storedId) => '$storedId@next';

  /// The installed pack's id behind [id] when it is a staged update's.
  static String? stagedFor(String id) => id.endsWith('@next') ? id.substring(0, id.length - 5) : null;

  /// The staged update in [store] as a theme under [nextId], joined to
  /// [stagedThemes]; null when there is none or it does not read.
  static PackTheme? loadStaged(PackStore store) {
    stagedThemes.clear();
    final e = store.staged();
    if (e == null) return null;
    final files = store.read(e);
    final pack = files == null ? null : parsePack(files.pack, fromGallery: e.gallery).pack;
    if (files == null || pack == null) return null;
    final t = fromPack(nextId(e.storedId), pack, files.pngPaths, files.scrims, origin: e.origin);
    if (t != null) stagedThemes.add(t);
    return t;
  }

  /// A pack shipped inside OpenDash, under its plain id: checked at build
  /// time by the test suite (`test/theme_pack/bundled_packs_test.dart`),
  /// not again on the scooter. [id] stands in for the pack's own in tests,
  /// beside the code theme of the same name. It names no picture: none of
  /// the bundled packs has one.
  static PackTheme? bundled(List<int> bytes, {String? id, CustomPainter? Function(DashPalette)? preview}) {
    final pack = parsePack(bytes, bundled: true).pack;
    if (pack == null || !PackCore.builtInIds.contains(pack.id) || pack.assets.isNotEmpty) return null;
    return fromPack(id ?? pack.id, pack, const {}, const {}, origin: '', preview: preview);
  }

  /// [e] as a theme; null when its files changed, or no longer parse. The
  /// gallery's copy of a built-in theme keeps the bundled copy's card
  /// picture.
  static PackTheme? load(PackStore store, StoredPack e, {bool verify = true}) {
    if (!PackStore.installedId(e.storedId, gallery: e.gallery)) return null;
    final files = store.read(e, verify: verify);
    if (files == null) return null;
    final pack = parsePack(files.pack, bundled: CockpitCarry.isCarried(e), fromGallery: e.gallery).pack;
    if (pack == null) return null;
    final builtIn = isBuiltInCopy(e.storedId);
    if (builtIn && (pack.id != e.storedId || !pack.galleryCopy)) return null;
    return fromPack(e.storedId, pack, files.pngPaths, files.scrims,
        origin: e.origin, preview: builtIn ? BundledPacks.previewOf(e.storedId) : null);
  }

  /// [id] is a built-in theme's that the gallery may carry a newer copy of:
  /// stored under that plain id, it takes the bundled copy's place.
  static bool isBuiltInCopy(String id) => PackCore.galleryIds.contains(id);

  /// The version of built-in theme [id] in use: its kept gallery copy's,
  /// else the bundled pack's (0 when neither is there).
  static int versionInUse(PackStore? store, String id) {
    final copy = store?.index().where((p) => p.storedId == id && !p.setAside).firstOrNull;
    return copy?.version ?? BundledPacks.versionOf(id);
  }

  /// An installed pack joins the themes; a built-in theme's gallery copy
  /// takes the bundled copy's place under the same id instead.
  static void add(DashSkin skin) {
    if (isBuiltInCopy(skin.id)) {
      supersede(skin);
      return;
    }
    installedThemes.removeWhere((t) => t.id == skin.id);
    installedThemes.add(skin);
  }

  /// [id] leaves the themes; for a built-in theme's gallery copy, the
  /// bundled copy is drawn again.
  static void drop(String id) {
    if (isBuiltInCopy(id)) return restoreBundled(id);
    installedThemes.removeWhere((t) => t.id == id);
  }

  static void clear() {
    installedThemes.clear();
    stagedThemes.clear();
    restoreAllBundled();
  }

  static const _alignments = {
    'topLeft': Alignment.topLeft,
    'topCenter': Alignment.topCenter,
    'topRight': Alignment.topRight,
    'centerLeft': Alignment.centerLeft,
    'center': Alignment.center,
    'centerRight': Alignment.centerRight,
    'bottomLeft': Alignment.bottomLeft,
    'bottomCenter': Alignment.bottomCenter,
    'bottomRight': Alignment.bottomRight,
  };

  /// HostChoices from a pack's names; null when they do not validate.
  static HostChoices? hostOf(PackHost h) {
    final role = PaletteRole.values.asNameMap();
    final host = HostChoices(
      statusStrip: StripEdge.values.byName(h.statusStrip),
      quickControls: QuickControlsPull.values.byName(h.quickControls),
      appsEntry: {for (final e in h.appsEntry) AppsEntry.values.byName(e)},
      telltales: TelltaleAnchor.values.byName(h.telltales),
      nav: NavPlacement.values.byName(h.nav),
      shade: h.shade ? ShadeStyle(radius: h.shadeRadius, fontFamily: h.shadeFamily, accent: role[h.shadeAccent]) : null,
      settingsKey: h.settingsKey,
      strip: StripStyle(
        slots: {for (final name in h.slots.keys) StripSlot.values.byName(name)},
        clear: h.stripClear,
        onCharging: h.stripOnCharging,
      ),
      lock: LockStyle(
        layout: LockLayout.values.byName(h.lockLayout),
        palette: h.lockPalette,
        keyShape: KeyShape.values.byName(h.lockLook.keyShape),
        slantedSlots: h.lockLook.slantedSlots,
        fontFamily: h.lockLook.fontFamily,
        accent: role[h.lockLook.accent],
        buttonRadius: h.lockLook.buttonRadius,
        filledButtons: h.lockLook.filledButtons,
        upperCase: h.lockLook.upperCase,
        emergencyHeight: h.lockLook.emergencyHeight,
        faceLeft: h.lockLook.faceLeft,
      ),
      settings: SettingsStyle(
        fontFamily: h.settings.fontFamily,
        upperCase: h.settings.upperCase,
        accent: role[h.settings.accent] ?? PaletteRole.bone,
        header: role[h.settings.header] ?? PaletteRole.ash,
        radius: h.settings.radius,
        slanted: h.settings.slanted,
        filled: h.settings.filled,
      ),
      chrome: ChromeStyle(fontFamily: h.chromeFamily, upperCase: h.chromeUpperCase),
      volume: switch (h.volume) {
        final v? => VolumeLook(style: VolumeStyle.meter, at: v.at, fontFamily: v.fontFamily, accent: role[v.accent], onCharging: v.onCharging),
        null => const VolumeLook(),
      },
      badge: h.badgeTop == null ? null : BadgePlace(top: h.badgeTop!, onCharging: h.badgeOnCharging),
      noticeAt: h.noticeAt,
    );
    return host.validate().isEmpty ? host : null;
  }

  /// A checked pack as a theme: over Classic, or its own layout. Null for a
  /// base this OpenDash does not have, or when a picture it names is not
  /// among [pngPaths]. [scrims] are the check's: keyed by element path, and
  /// `classic.<region>` and `lock.<region>`.
  static PackTheme? fromPack(String storedId, Pack pack, Map<String, String> pngPaths, Map<String, double> scrims,
      {String origin = '', CustomPainter? Function(DashPalette)? preview}) {
    final layout = pack.dash is PackElements;
    if (pack.dash case PackBase(:final id) when id != 'classic') return null;
    final host = layout ? hostOf(pack.host) : null;
    if (layout && host == null) return null;
    // The code Classic itself: this runs while the registry is being built.
    final base = codeClassic;
    // [regions]: scrim name to where it lies.
    BackgroundSpec? ground(PackGround g, PackPalette p, Map<String, Rect> regions) => switch (g) {
          PackSolid(:final color) => BackgroundSpec.solid(p.colors.role(color) ?? p.colors.ink),
          PackGradient(:final colors, :final stops, :final begin, :final end) => BackgroundSpec.gradient(
              [for (final c in colors) p.colors.role(c) ?? p.colors.ink],
              stops: stops,
              begin: _alignments[begin] ?? Alignment.topCenter,
              end: _alignments[end] ?? Alignment.bottomCenter,
            ),
          PackImage(:final asset) => pngPaths[asset] == null
              ? null
              : ImageBackground(pngPaths[asset]!, ink: p.colors.ink, scrims: [
                  for (final MapEntry(:key, :value) in regions.entries)
                    if (scrims[key] case final s? when s > 0) ScrimRegion(value, s),
                ]),
        };

    // A layout's scrims are drawn under each element by the theme; core's
    // strip, drawn with no band of its own, has its own.
    final dashRegions = layout
        ? {if (pack.host.stripClear) StripStyle.regionId: StripStyle.band}
        : {for (final r in base.protectedRegions) 'classic.${r.id}': r.rect};
    final lockRegions = {for (final r in PackCore.lockRegionsFor(pack.host.lockLayout, faceLeft: pack.host.lockLook.faceLeft)) 'lock.${r.id}': r.rect};
    final grounds = <String, Map<String, BackgroundSpec>>{};
    for (final b in pack.backgrounds) {
      final byPalette = <String, BackgroundSpec>{};
      for (final p in pack.palettes) {
        final g = ground(p.light ? b.light : b.dark, p, dashRegions);
        if (g == null) return null;
        byPalette[p.name] = g;
      }
      grounds[b.id] = byPalette;
    }
    final lockGrounds = <String, BackgroundSpec>{};
    if (pack.lock?.background case final b?) {
      for (final p in pack.palettes) {
        final g = ground(p.light ? b.light : b.dark, p, lockRegions);
        if (g == null) return null;
        lockGrounds[p.name] = g;
      }
    }
    for (final asset in _elementPictures(pack)) {
      if (pngPaths[asset] == null) return null;
    }
    return PackTheme(
      id: storedId,
      name: pack.name,
      base: layout ? null : base,
      layout: layout ? pack : null,
      layoutHost: host ?? const HostChoices(),
      pictures: layout ? pngPaths : const {},
      scrims: layout ? scrims : const {},
      ownPicture: pack.ownPicture,
      palettes: [for (final p in pack.palettes) PaletteSpec(p.id, dashThemeOf(p.name, p.colors))],
      bundled: pack.bundled,
      keepsUnderBanner: (pack.bundled || pack.galleryCopy) && waiversOf(pack.id).contains(PackWaiver.mustHaveInBannerReach),
      previewOf: preview,
      grounds: grounds,
      backgroundNames: {for (final b in pack.backgrounds) b.id: b.name},
      lockGrounds: lockGrounds,
      credits: ThemeCredits(author: pack.credits.author, license: pack.credits.license, note: _creditNote(pack.credits)),
      family: switch (pack.family) {
        final f? => ThemeFamily(f.id, f.name, f.blurb),
        null => null,
      },
      origin: origin,
    );
  }

  /// The pack's note and, under it, everyone whose work it carries: what
  /// Licences shows. An address is text, never opened here.
  static String? _creditNote(PackCredits c) {
    final lines = [
      if (c.note.isNotEmpty) c.note,
      for (final t in c.thirdParty) '${t.what}, by ${t.author}. Licence: ${t.license}${t.url.isEmpty ? '' : '. ${t.url}'}',
    ];
    return lines.isEmpty ? null : lines.join('\n\n');
  }

  static Iterable<String> _elementPictures(Pack pack) sync* {
    Iterable<String> walk(List<PackElement> list) sync* {
      for (final e in list) {
        switch (e) {
          case PackImageElement(:final asset):
            yield asset;
          case PackControl():
            yield* walk(e.inner.toList());
          case PackGroup(:final children):
            yield* walk(children);
          case PackPages(:final pages):
            for (final p in pages) {
              yield* walk(p);
            }
          default:
        }
      }
    }

    if (pack.dash case PackElements(:final elements)) yield* walk(elements);
    yield* walk(pack.charging ?? const []);
    yield* walk(pack.lock?.elements ?? const []);
  }
}
