import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_catalog.dart';
import '../../providers/mock_provider.dart';
import '../../state/access_state.dart';
import '../../state/apps_state.dart';
import '../../state/catalog_state.dart';
import '../../state/new_apps_state.dart';
import '../../state/ota_shield_state.dart';
import '../../state/ota_state.dart';
import '../../state/theme_state.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/overlays/alert_overlay.dart';
import '../../widgets/overlays/call_overlay.dart';
import '../../theme/tokens.dart';
import '../../screens/settings/settings_look.dart';
import '../../screens/settings/widgets.dart';
import 'app_icons.dart';
import 'outside_apps_section.dart';
import '../../state/outside_apps.dart';
import '../../widgets/controls/edge_swipe.dart';
import '../../services/analytics_logger.dart';
import '../../services/build_info.dart';
import '../../services/diagnostics_methods.dart';
import '../../state/scooter_capabilities.dart';

class AppLauncherScreen extends ConsumerWidget {
  const AppLauncherScreen({super.key});

  static const railWidth = 300.0;
  static const contentLeft = railWidth + 48;
  static const gap = 20.0;

  /// Three to a row across what the rail leaves.
  static const cardWidth = (1280 - contentLeft - DashSpace.gutter - 2 * gap) / 3;
  static const cardHeight = 236.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(appLauncherOpenProvider);
    final shift = ref.watch(alertBannerShiftProvider) + ref.watch(callBarShiftProvider);
    // Rises from the bottom, like an app drawer: the dashboard's bottom edge
    // is where the swipe that opens it starts (`AppsSwipeZone`).
    return AnimatedPositioned(
      duration: DashMotion.normal,
      curve: Curves.easeOutCubic,
      left: 0,
      top: open ? shift : 768,
      width: 1280,
      height: 768 - shift,
      child: open ? const _Body() : const SizedBox.shrink(),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body();

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  CatalogApp? _confirmApp;

  /// The size of what [_confirmApp] would download, once GitHub has said.
  int? _confirmSize;

  void _confirm(CatalogApp app) {
    logModalShow('install_confirm', reason: app.id);
    setState(() {
      _confirmApp = app;
      _confirmSize = null;
    });
    // Brave is over 200 MB: said before the download, not found out
    // during it. The install reuses this answer (`AppManagerNotifier._newest`).
    ref.read(appManagerProvider.notifier).lookup(app).then((r) {
      if (mounted && _confirmApp == app) setState(() => _confirmSize = r?.size);
    });
  }
  bool _stockDialog = false;

  /// New apps shown on this visit. They go to [NewAppsNotifier.seen] when
  /// first shown, so they are old news next visit, but keep their mark
  /// until Apps is closed.
  final _marked = <String>{};

  void _noteNew(Iterable<String> ids) {
    final fresh = ids.where((id) => !_marked.contains(id)).toList();
    if (fresh.isEmpty) return;
    _marked.addAll(fresh);
    // Not during build: it changes what the rail watches.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(newAppsProvider.notifier).seen(fresh);
    });
  }

  /// A withdrawn app the rider has, whose tile was tapped.
  CatalogApp? _revokedApp;

  void _closeRevoked(String button) {
    uiModalButton('app_revoked', button);
    logModalDismiss('app_revoked', reason: 'user', extra: {'button': button, 'id': _revokedApp?.id});
    setState(() => _revokedApp = null);
  }

  /// An app on a bad version whose "Go back" was tapped, and the
  /// release it would go back to.
  (CatalogApp, String)? _rollbackApp;
  int? _rollbackSize;

  void _closeRollback(String button) {
    uiModalButton('app_rollback', button);
    logModalDismiss('app_rollback', reason: 'user', extra: {'button': button, 'id': _rollbackApp?.$1.id});
    setState(() => _rollbackApp = null);
  }

  /// Notification access, which is what puts a projection app's music on
  /// the dashboard. True until the platform says otherwise, so the hint
  /// never flashes up for a rider who has allowed it.

  void _launch(CatalogApp app) {
    uiTap('app-tile', {'id': app.id});
    if (app.id == CatalogApp.stockDashboardId) {
      logModalShow('stock_dashboard_dialog', reason: 'user');
      setState(() => _stockDialog = true);
      return;
    }
    // What the app needs is asked for before it opens, so its own setup
    // (pairing a phone to CarPlay) is not interrupted for a permission.
    _withAccess(app, 'Before ${app.name} opens', {Access.overlay}, () => ref.read(appManagerProvider.notifier).launch(app));
  }

  /// Everything [app] will want, [required] included, then [go].
  void _withAccess(CatalogApp app, String title, Set<Access> required, VoidCallback go) {
    ref.read(accessProvider.notifier).ask(
      title: title,
      accesses: [
        ...required,
        if (!required.contains(Access.overlay)) Access.overlay,
        if (app.projection) Access.music,
        Access.front,
      ],
      required: required,
      scope: app.id,
      then: () {
        if (mounted) go();
      },
    );
  }

  void _closeStockDialog([String button = 'cancel']) {
    uiModalButton('stock_dashboard', button);
    logModalDismiss('stock_dashboard_dialog', reason: 'user', extra: {'button': button});
    setState(() => _stockDialog = false);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(appManagerProvider.notifier).refresh();
    });
    Future.microtask(() {
      if (mounted) ref.read(accessProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(uiThemeProvider);
    final statuses = ref.watch(appManagerProvider);
    final catalog = ref.watch(catalogProvider);
    final beta = ref.watch(betaChannelProvider);
    final wifi = ref.watch(vehicleProvider.select((v) => v.wifiConnected));
    // Removed or turned off on this scooter: no tile that cannot open.
    final stockGone = ref.watch(stockMissingProvider) != null ||
        !ref.watch(scooterCapabilitiesProvider.select((c) => c.diagnostics(DiagMethod.execute)));
    final focus = ref.watch(appsFocusProvider);
    final section = ref.watch(appsSectionProvider);
    final fresh = ref.watch(newAppsProvider);
    final outside = ref.watch(outsideAppsProvider);
    bool listed(AppSection s) => switch (s) {
          AppSection.warned => outside.warned.isNotEmpty,
          AppSection.other => outside.other.isNotEmpty,
          _ => true,
        };
    _noteNew(catalog.where((a) => a.section == section && fresh.contains(a.id)).map((a) => a.id));

    // A swipe down puts the drawer away, by distance or a flick as the swipe
    // up opens it; taps on the tiles are not taken, and a list scrolled
    // inside it scrolls.
    return EdgeSwipe(
      target: 'apps-swipe-down',
      down: true,
      claim: true,
      onSwipe: () {
        uiSwipe('apps-swipe-down');
        ref.read(appLauncherOpenProvider.notifier).close();
      },
      child: ColoredBox(
      key: const ValueKey('apps-body'),
      color: theme.ink,
      child: Stack(
        children: [
          // The parts of Apps, as Settings has its sections, and the way to
          // the stock dashboard under them.
          Positioned(
            left: 0,
            top: DashSpace.overlayTop,
            bottom: 0,
            width: AppLauncherScreen.railWidth,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                children: [
                  for (final s in AppSection.values)
                    // Its row stays while open, so the page does not vanish under the rider.
                    if (listed(s) || s == section)
                    SettingsRailItem(
                      key: ValueKey('apps-section-${s.name}'),
                      label: s.label,
                      active: s == section,
                      glyph: s == AppSection.warned ? (_) => Icon(Icons.warning_rounded, size: 24, color: DashColors.warning) : null,
                      // An update waiting, or an app not yet seen, is shown where its tile is.
                      badge: s != section &&
                          catalog.any((a) => a.section == s && (statuses[a.id] == AppStatus.updateAvailable || fresh.contains(a.id))),
                      badgeKey: 'apps-section-badge-${s.name}',
                      onTap: () {
                        uiTap('apps-section', {'section': s.name});
                        ref.read(appsSectionProvider.notifier).set(s);
                      },
                    ),
                  if (!stockGone) ...[
                    Padding(
                      padding: EdgeInsets.fromLTRB(DashSpace.gutter, 6, 24, 6),
                      child: Divider(color: theme.slate, height: 1, thickness: 1),
                    ),
                    SettingsRailItem(
                      key: const ValueKey('app-${CatalogApp.stockDashboardId}'),
                      label: 'Stock dashboard',
                      icon: Icons.speed_rounded,
                      active: false,
                      onTap: () => _launch(catalog.firstWhere((a) => a.id == CatalogApp.stockDashboardId)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            left: AppLauncherScreen.railWidth,
            top: DashSpace.overlayTop,
            bottom: 24,
            child: VerticalDivider(color: theme.slate, width: 1, thickness: 1),
          ),
          Positioned(
            left: AppLauncherScreen.contentLeft,
            right: DashSpace.gutter,
            top: DashSpace.overlayTop + 12,
            bottom: 0,
            child: AnimatedSwitcher(
              duration: DashMotion.fast,
              switchInCurve: Curves.linear,
              switchOutCurve: Curves.linear,
              transitionBuilder: DashMotion.fadeThrough,
              layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
              child: SingleChildScrollView(
                key: ValueKey(section),
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 120),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.explainer,
                    key: const ValueKey('apps-explainer'),
                    style: DashText.caption(20, color: theme.bone),
                  ),
                  if (section == AppSection.warned || section == AppSection.other) ...[
                    const SizedBox(height: 20),
                    if (section == AppSection.warned && outside.warned.isNotEmpty)
                      WarnedAppsList(apps: outside.warned)
                    else if (section == AppSection.other && outside.other.isNotEmpty)
                      OtherAppsList(apps: outside.other)
                    else
                      Text('Nothing here now.', key: const ValueKey('apps-outside-empty'), style: DashText.caption(20, color: theme.ash)),
                  ] else ...[
                  const SizedBox(height: 4),
                  // Release downloads over mobile data have resolved and
                  // connected and then never answered; Wi-Fi is what has worked.
                  Text(
                    wifi
                        ? 'Install and update apps on Wi-Fi. Downloads often fail on mobile data.'
                        : 'Not on Wi-Fi. Connect to Wi-Fi to install or update apps.',
                    key: const ValueKey('apps-wifi-hint'),
                    style: DashText.caption(18, color: wifi ? theme.ash : DashColors.warning),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: AppLauncherScreen.gap,
                    runSpacing: AppLauncherScreen.gap,
                    children: [
                      for (final app in catalog.where((a) =>
                          a.section == section &&
                          // Removed for a way back and not installed again: kept, hidden or not.
                          (a.shownWith(statuses[a.id], build: BuildInfo.number ?? 0, beta: beta) ||
                              ref.read(appManagerProvider.notifier).rollbackPending(a.id))))
                        _AppCard(
                          key: ValueKey('app-${app.id}'),
                          app: app,
                          focused: focus == app.id,
                          isNew: _marked.contains(app.id),
                          status: statuses[app.id] ?? AppStatus.notInstalled,
                          // Already downloaded and checked: nothing left to
                          // ask before the installer, which asks itself.
                          onInstall: app.comingSoon
                              ? null
                              : statuses[app.id] == AppStatus.ready
                                  ? () {
                                      // It went unlogged: a second install looked like one with no tap.
                                      uiTap('app-install', {'id': app.id, 'ready': true});
                                      ref.read(appManagerProvider.notifier).install(app);
                                    }
                                  : () {
                                      uiTap('app-install', {'id': app.id});
                                      _withAccess(app, 'Before ${app.name} is installed', {Access.install}, () => _confirm(app));
                                    },
                          onLaunch: app.comingSoon ? null : () => _launch(app),
                          onCancel: () {
                            uiTap('app-cancel', {'id': app.id});
                            ref.read(appManagerProvider.notifier).cancel(app);
                          },
                          onUpdate: () {
                            uiTap('app-update', {'id': app.id});
                            _withAccess(app, 'Before ${app.name} is updated', {Access.install},
                                () => ref.read(appManagerProvider.notifier).update(app));
                          },
                          newerVersion: ref.read(appManagerProvider.notifier).newerVersion(app.id),
                          heldVersion: ref.read(appManagerProvider.notifier).heldVersion(app.id),
                          rollbackVersion: ref.read(appManagerProvider.notifier).rollbackVersion(app.id),
                          noFixYet: ref.read(appManagerProvider.notifier).noFixYet(app.id),
                          onRollback: (version) {
                            uiTap('app-rollback', {'id': app.id});
                            _withAccess(app, 'Before ${app.name} is installed', {Access.install}, () {
                              logModalShow('app_rollback', reason: app.id);
                              setState(() {
                                _rollbackApp = (app, version);
                                _rollbackSize = null;
                              });
                              // The size, as the install confirm says it (and the
                              // answer the download then reuses).
                              ref.read(appManagerProvider.notifier).lookup(app).then((r) {
                                if (mounted && _rollbackApp?.$1 == app) setState(() => _rollbackSize = r?.size);
                              });
                            });
                          },
                          onRevoked: () {
                            uiTap('app-revoked', {'id': app.id});
                            logModalShow('app_revoked', reason: app.id);
                            setState(() => _revokedApp = app);
                          },
                        ),
                    ],
                  ),
                  ],
                ],
              ),
              ),
            ),
          ),
          // Whatever access is off, in one place, for a rider who said
          // "not now" or switched one off since.
          if (ref.watch(accessProvider.select((v) => v.missing.length)) case final off when off > 0)
            Positioned(
              left: AppLauncherScreen.contentLeft,
              right: DashSpace.gutter,
              bottom: DashSpace.bodyBottom,
              child: Row(
                key: const ValueKey('apps-access'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      off == 1 ? 'One thing OpenDash needs from Android is off' : '$off things OpenDash needs from Android are off',
                      style: DashText.caption(18, color: theme.ash),
                    ),
                  ),
                  const SizedBox(width: 20),
                  GestureDetector(
                    key: const ValueKey('apps-access-review'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      uiTap('apps-access');
                      ref.read(accessProvider.notifier).review();
                    },
                    child: Container(
                      height: DashTouch.control,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(DashRadius.button),
                        border: Border.all(color: theme.slate, width: 1.5),
                      ),
                      child: Text('Review', style: DashText.value(18)),
                    ),
                  ),
                ],
              ),
            ),
          if (_confirmApp != null)
            Positioned.fill(
              child: ConfirmCard(
                width: 420,
                title: 'Install ${_confirmApp!.name}?',
                body: 'The newest ${_confirmApp!.appName.isEmpty ? _confirmApp!.name : _confirmApp!.appName} release will be '
                    "downloaded from ${_confirmApp!.source} and checked against its developer's signing key "
                    'before it is installed.\n'
                    '${_confirmSize == null ? '' : 'The download is ${megabytes(_confirmSize!)}.\n'}'
                    '${wifi ? '' : 'You are not on Wi-Fi: the download may fail on mobile data.\n'}'
                    '${_confirmApp!.license} license.',
                primaryLabel: 'Install',
                onPrimary: () {
                  final app = _confirmApp!;
                  logModalDismiss('install_confirm', reason: 'user', extra: {'button': 'install', 'id': app.id});
                  setState(() => _confirmApp = null);
                  ref.read(appManagerProvider.notifier).install(app);
                },
                secondaryLabel: 'Cancel',
                onSecondary: () {
                  logModalDismiss('install_confirm', reason: 'user', extra: {'button': 'cancel', 'id': _confirmApp!.id});
                  setState(() => _confirmApp = null);
                },
              ),
            ),
          if (_revokedApp case final app?)
            Positioned.fill(
              key: const ValueKey('revoked-dialog'),
              child: ConfirmCard(
                width: 520,
                title: 'Remove ${app.name}',
                titleColor: DashColors.warning,
                body: '${app.name} has been taken off OpenDash\'s list of apps because it can no longer be trusted. '
                    'It gets no more updates, and it is safest to remove it.\n\n'
                    'Remove asks for your passcode, then opens its page in Android. Tap Uninstall there.',
                primaryLabel: 'Remove',
                onPrimary: () {
                  _closeRevoked('remove');
                  ref.read(appManagerProvider.notifier).openAppInfo(app);
                },
                secondaryLabel: 'Not now',
                onSecondary: () => _closeRevoked('not_now'),
              ),
            ),
          if (_rollbackApp case (final app, final version))
            Positioned.fill(
              key: const ValueKey('rollback-dialog'),
              child: ConfirmCard(
                width: 520,
                title: 'Go back to $version',
                titleColor: DashColors.warning,
                body: ('Going back removes ${app.name} and its data, then installs $version.\n'
                        '${_rollbackSize == null ? '' : 'The download is ${megabytes(_rollbackSize!)}.\n'}'
                        '${wifi ? '' : 'You are not on Wi-Fi: the download may fail on mobile data.'}')
                    .trimRight(),
                primaryLabel: 'Go back',
                onPrimary: () {
                  _closeRollback('go_back');
                  ref.read(appManagerProvider.notifier).rollback(app);
                },
                secondaryLabel: 'Cancel',
                onSecondary: () => _closeRollback('cancel'),
              ),
            ),
          const Positioned.fill(child: WarnedOpenScreen()),
          if (_stockDialog)
            Positioned.fill(
              key: const ValueKey('stock-dashboard-dialog'),
              child: ConfirmCard(
                width: 520,
                title: 'Open stock dashboard',
                body: 'Launches the original stock dashboard.\n\n'
                    'To return to OpenDash: tap "← OpenDash" at the top of the screen. '
                    'Restarting the scooter (stock Settings → Reboot Scooter) also '
                    'brings OpenDash back, button or no button.',
                primaryLabel: 'Open stock',
                onPrimary: () {
                  _closeStockDialog('open_stock');
                  ref.read(appManagerProvider.notifier).openStock(appCatalog.firstWhere((a) => a.id == CatalogApp.stockDashboardId));
                },
                secondaryLabel: 'Cancel',
                onSecondary: _closeStockDialog,
              ),
            ),
        ],
      ),
      ),
    );
  }
}

class _AppCard extends ConsumerStatefulWidget {
  const _AppCard({
    super.key,
    required this.app,
    required this.status,
    this.onInstall,
    this.onLaunch,
    this.onUpdate,
    this.onCancel,
    this.newerVersion,
    this.onRevoked,
    this.heldVersion,
    this.rollbackVersion,
    this.noFixYet = false,
    this.onRollback,
    this.focused = false,
    this.isNew = false,
  });

  /// Not seen on Apps before this visit.
  final bool isNew;

  /// The tile Apps was opened on from the dashboard ("GET MAPS").
  final bool focused;
  final CatalogApp app;
  final AppStatus status;
  final VoidCallback? onInstall;
  final VoidCallback? onLaunch;
  final VoidCallback? onUpdate;

  /// Takes the app out of the download queue, or stops its download.
  final VoidCallback? onCancel;

  /// The release an Update would fetch, when there is one.
  final String? newerVersion;

  /// Says why a withdrawn app should go, and leads to removing it.
  final VoidCallback? onRevoked;

  /// The installed version, when the catalogue holds riders off it.
  final String? heldVersion;

  /// The release a bad version can go back to, when one is offered.
  final String? rollbackVersion;

  /// GitHub has answered for the bad version with nothing to go back to.
  final bool noFixYet;
  final void Function(String version)? onRollback;

  @override
  ConsumerState<_AppCard> createState() => _AppCardState();
}

class _AppCardState extends ConsumerState<_AppCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(uiThemeProvider);
    final app = widget.app;
    final status = widget.status;
    final isBusy = status == AppStatus.queued || status == AppStatus.downloading || status == AppStatus.installing;
    final look = SettingsLook.of(context);
    // Withdrawn from the catalogue, and still on the head unit: the tile
    // leads to removing it, not to opening or updating it.
    final revoked = app.revoked && status.present;
    // A bad version: no update but the way back, when there is one. One
    // with a newer fixed release is updated as usual, under the warning.
    final held = !revoked && widget.heldVersion != null && status.present;
    final goBack = held && status == AppStatus.installed ? widget.rollbackVersion : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: app.comingSoon || isBusy ? null : (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: app.comingSoon || isBusy
          ? null
          : () {
              HapticFeedback.lightImpact();
              // The card does what its one button would: open the app (an
              // update waiting does not stop that), or offer to install it.
              // Tapping the tile of an app that was not installed used to do
              // nothing.
              if (revoked) {
                widget.onRevoked?.call();
              } else if (status.present) {
                widget.onLaunch?.call();
              } else {
                widget.onInstall?.call();
              }
            },
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: DashMotion.fast,
        child: AnimatedContainer(
          key: widget.focused ? ValueKey('app-focus-${app.id}') : null,
          duration: DashMotion.fast,
          width: AppLauncherScreen.cardWidth,
          height: AppLauncherScreen.cardHeight,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: BoxDecoration(
            color: theme.inkLift,
            borderRadius: BorderRadius.circular(look.radius ?? DashRadius.card),
            border: Border.all(
              color: widget.focused ? look.accentColor : _down ? theme.bone.withValues(alpha: 0.3) : theme.slate,
              width: widget.focused ? 3 : 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: theme.ink,
                      borderRadius: BorderRadius.circular((look.radius ?? DashRadius.card) - 2),
                      border: Border.all(color: theme.slate, width: 1),
                    ),
                    child: Center(child: AppIcon(app: app, color: app.comingSoon ? theme.ash : theme.bone, size: 36)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: look.label(DashText.value(22, color: app.comingSoon ? theme.ash : theme.bone), 22),
                        ),
                        // The app's own name, where the tile is named for what it does.
                        if (app.appName.isNotEmpty && !app.comingSoon) ...[
                          const SizedBox(height: 2),
                          Text(
                            app.appName,
                            key: ValueKey('app-name-${app.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DashText.caption(18, color: theme.ash),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // What it is for, in plain words: the name alone says nothing
              // to a rider who has not heard of it.
              Text(
                app.description,
                key: ValueKey('app-description-${app.id}'),
                maxLines: held ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                style: DashText.caption(18, color: theme.ash),
              ),
              const Spacer(),
              if (!revoked && !held && (widget.isNew || app.recommended || app.requiresPhone != null)) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (widget.isNew) _Tag('New', key: ValueKey('app-new-${app.id}'), color: look.accentColor),
                    if (app.recommended) _Tag('Recommended', key: ValueKey('app-recommended-${app.id}'), color: look.accentColor),
                    if (app.requiresPhone case final phone?) _Tag(phone, color: theme.ash),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              // In two lines where it needs them, without the tile's tags.
              if (revoked)
                Text(
                  'No longer safe to keep. Tap to remove',
                  key: ValueKey('app-revoked-${app.id}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption(18, color: DashColors.warning),
                )
              else ...[
              if (held)
                Text(
                  'This version has problems',
                  key: ValueKey('app-held-${app.id}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption(18, color: DashColors.warning),
                ),
              // Said only once GitHub has answered with nothing to offer.
              if (held && widget.noFixYet && status == AppStatus.installed)
                Text(
                  "A fixed version isn't out yet",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption(18, color: theme.ash),
                ),
              if (goBack != null)
                SizedBox(
                  height: 36,
                  child: Row(
                    children: [
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _PillButton(
                            key: ValueKey('app-rollback-${app.id}'),
                            // The version is in the confirm: the tile is too narrow for it.
                            label: 'Go back',
                            onTap: () => widget.onRollback?.call(goBack),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _ActionButton(status: status, onLaunch: widget.onLaunch),
                    ],
                  ),
                )
              else
              SizedBox(
                height: 36,
                child: Row(
                  children: [
                    Expanded(
                      child: _StatusLine(
                        status: status,
                        comingSoon: app.comingSoon,
                        unverified: app.downloadable && !app.pinned && !status.present,
                        newerVersion: widget.newerVersion,
                        shield: app.id == CatalogApp.otaShieldId && status == AppStatus.installed ? ref.watch(otaShieldProvider)?.running : null,
                      ),
                    ),
                    if (!app.comingSoon)
                      status == AppStatus.queued || status == AppStatus.downloading
                          ? _ActionButton(status: status, onCancel: widget.onCancel)
                          : isBusy
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: theme.ash),
                                )
                              : _ActionButton(
                                  status: status, onInstall: widget.onInstall, onLaunch: widget.onLaunch, onUpdate: widget.onUpdate),
                  ],
                ),
              ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A short fact on a tile: "Recommended", "Needs an iPhone".
class _Tag extends StatelessWidget {
  const _Tag(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final look = SettingsLook.of(context);
    return Container(
      height: 30,
      constraints: const BoxConstraints(maxWidth: AppLauncherScreen.cardWidth - 32),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(look.radius ?? DashRadius.chip),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashText.caption(18, color: color)),
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status, required this.comingSoon, required this.unverified, this.newerVersion, this.shield});
  final AppStatus status;
  final bool comingSoon;
  final String? newerVersion;

  /// OTA Shield's block, running or not, once its daemon has been asked.
  final bool? shield;

  /// No signing key on record: `AppManagerNotifier.install` refuses it.
  final bool unverified;

  @override
  Widget build(BuildContext context) {
    if (comingSoon) return Text('Coming soon', style: DashText.caption(18, color: DashColors.ash));
    if (unverified) return Text('Unverified', style: DashText.caption(18, color: DashColors.warning));
    if (shield case final running?) {
      return Text(running ? 'Blocking updates' : 'Not blocking',
          key: const ValueKey('shield-tile-status'), style: DashText.caption(18, color: running ? DashColors.eco : DashColors.warning));
    }
    final (label, color) = switch (status) {
      AppStatus.notInstalled => ('Not installed', DashColors.ash),
      AppStatus.queued => ('Queued', DashColors.ash),
      AppStatus.ready => ('Ready to install', DashColors.eco),
      AppStatus.downloading => ('Downloading…', DashColors.ash),
      AppStatus.installing => ('Installing…', DashColors.ash),
      AppStatus.installed => ('Installed', DashColors.eco),
      AppStatus.updateAvailable => (newerVersion == null ? 'Update available' : 'Update: $newerVersion', DashColors.warning),
    };
    return Text(label, style: DashText.caption(18, color: color));
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.status, this.onInstall, this.onLaunch, this.onUpdate, this.onCancel});
  final VoidCallback? onCancel;
  final AppStatus status;
  final VoidCallback? onInstall;
  final VoidCallback? onLaunch;
  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final (label, onTap) = switch (status) {
      AppStatus.notInstalled || AppStatus.ready => ('Install', onInstall),
      AppStatus.queued || AppStatus.downloading => ('Cancel', onCancel),
      AppStatus.updateAvailable => ('Update', onUpdate),
      AppStatus.installed => ('Launch', onLaunch),
      _ => (null, null),
    };
    if (label == null) return const SizedBox.shrink();
    return _PillButton(label: label, onTap: onTap, color: status == AppStatus.installed ? DashColors.eco : null);
  }
}

/// A tile's one button.
class _PillButton extends StatelessWidget {
  const _PillButton({super.key, required this.label, this.onTap, this.color});
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = SettingsLook.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        onTap?.call();
      },
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: DashColors.slate,
          borderRadius: BorderRadius.circular(s.radius ?? DashRadius.button),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            s.cased(label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: s.label(DashText.value(18, color: color ?? DashColors.bone), 22),
          ),
        ),
      ),
    );
  }
}

/// A download's size as a rider reads it: "213 MB", "9.5 MB".
String megabytes(int bytes) {
  final mb = bytes / 1e6;
  return mb >= 10 ? '${mb.round()} MB' : '${mb.toStringAsFixed(1)} MB';
}
