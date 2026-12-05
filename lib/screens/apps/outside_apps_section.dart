import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/analytics_logger.dart';
import '../../services/platform_provider.dart';
import '../../services/platform_service.dart';
import '../../state/apps_state.dart';
import '../../state/outside_apps.dart';
import '../../state/theme_state.dart';
import '../../theme/colors.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../settings/settings_look.dart';
import '../settings/widgets.dart';

/// An app's own launcher icon, read once per package.
final appIconProvider = FutureProvider.family<Uint8List?, String>((ref, package) async {
  try {
    return await ref.read(platformServiceProvider).appIcon(package);
  } catch (_) {
    return null;
  }
});

class _Icon extends ConsumerWidget {
  const _Icon(this.app, {this.size = 56});
  final InstalledApp app;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(uiThemeProvider);
    final png = ref.watch(appIconProvider(app.package)).value;
    return SizedBox(
      width: size,
      height: size,
      child: png != null
          ? Image.memory(png, width: size, height: size, gaplessPlayback: true)
          : DecoratedBox(
              decoration: BoxDecoration(color: theme.ink, borderRadius: BorderRadius.circular(DashRadius.chip), border: Border.all(color: theme.slate)),
              child: Center(child: Text(app.label.characters.first.toUpperCase(), style: DashText.title(size * 0.45, color: theme.bone))),
            ),
    );
  }
}

/// Apps → Warnings: each installed app the catalogue warns about, why, and
/// the way to remove it (Android's own uninstall). Opening one anyway is
/// there, smaller, and leads to [WarnedOpenScreen].
class WarnedAppsList extends ConsumerWidget {
  const WarnedAppsList({super.key, required this.apps});
  final List<WarnedApp> apps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(uiThemeProvider);
    final n = apps.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          n == 1 ? 'One app OpenDash warns about is on this scooter' : '$n apps OpenDash warns about are on this scooter',
          key: const ValueKey('flagged-count'),
          style: DashText.title(24, color: DashColors.warning),
        ),
        const SizedBox(height: 16),
        for (final w in apps) ...[
          Container(
            key: ValueKey('flagged-app-${w.app.package}'),
            width: double.infinity,
            padding: const EdgeInsets.all(DashSpace.cardPad),
            decoration: BoxDecoration(
              color: theme.inkLift,
              borderRadius: BorderRadius.circular(DashRadius.card),
              border: Border.all(color: DashColors.warning.withValues(alpha: 0.7), width: 1.5),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Icon(w.app),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.app.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashText.value(24, color: theme.bone)),
                      const SizedBox(height: 4),
                      Text('Part of ${w.name}', style: DashText.caption(20, color: theme.ash)),
                      const SizedBox(height: 8),
                      Text(w.reason, key: ValueKey('flagged-reason-${w.app.package}'), style: DashText.caption(20, color: theme.bone)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          PrimaryButton(
                            'Remove',
                            key: ValueKey('flagged-remove-${w.app.package}'),
                            color: DashColors.warning,
                            onTap: () => ref.read(outsideAppsProvider.notifier).remove(w),
                          ),
                          const SizedBox(width: 16),
                          TextButtonLink(
                            'Open anyway',
                            key: ValueKey('flagged-open-${w.app.package}'),
                            color: theme.ash,
                            onTap: () => ref.read(warnedOpenProvider.notifier).ask(w),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

/// Apps → Other apps: every other app on the scooter, with its own icon
/// and name, opened like an app for a stop.
class OtherAppsList extends ConsumerWidget {
  const OtherAppsList({super.key, required this.apps});
  final List<InstalledApp> apps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(uiThemeProvider);
    final look = SettingsLook.of(context);
    return Column(
      children: [
        for (final (i, app) in apps.indexed) ...[
          if (i > 0) Divider(color: theme.slate, height: 1, thickness: 1),
          GestureDetector(
            key: ValueKey('other-app-${app.package}'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.lightImpact();
              uiTap('other-app');
              ref.read(appManagerProvider.notifier).launchOutside(app, id: 'other');
            },
            child: SizedBox(
              height: DashTouch.min,
              child: Row(
                children: [
                  _Icon(app, size: 48),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(app.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: look.label(DashText.value(22, color: theme.bone), 22)),
                  ),
                  Text('Open', style: DashText.value(20, color: theme.ash)),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Before an app the catalogue warns about opens: what it may do, and
/// "Open anyway" held back [WarnedOpenNotifier.hold] seconds. Cancel is
/// the big button, and always there.
class WarnedOpenScreen extends ConsumerWidget {
  const WarnedOpenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(warnedOpenProvider);
    if (s == null) return const SizedBox.shrink();
    final theme = ref.watch(uiThemeProvider);
    final w = s.app;
    return GestureDetector(
      key: const ValueKey('flagged-open-screen'),
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: theme.ink,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(120, 72, 120, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_rounded, size: 64, color: DashColors.warning),
              const SizedBox(height: 20),
              Text('${w.app.label} can harm your scooter', style: DashText.title(32, color: DashColors.warning)),
              const SizedBox(height: 16),
              Text('Part of ${w.name}. ${w.reason}', style: DashText.caption(22, color: theme.bone)),
              const SizedBox(height: 12),
              Text(
                'OpenDash cannot see or stop what it does. It opens only while you are stopped, '
                'and OpenDash comes back when you ride off.',
                style: DashText.caption(22, color: theme.ash),
              ),
              const Spacer(),
              Row(
                children: [
                  GestureDetector(
                    key: const ValueKey('flagged-open-cancel'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      ref.read(warnedOpenProvider.notifier).cancel('cancel');
                    },
                    child: Container(
                      height: DashTouch.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 64),
                      decoration: BoxDecoration(color: theme.slate, borderRadius: BorderRadius.circular(DashRadius.button)),
                      child: Center(widthFactor: 1, child: Text('Cancel', style: DashText.value(24, color: theme.bone))),
                    ),
                  ),
                  const SizedBox(width: 32),
                  GestureDetector(
                    key: const ValueKey('flagged-open-anyway'),
                    behavior: HitTestBehavior.opaque,
                    onTap: s.ready ? () => ref.read(warnedOpenProvider.notifier).open() : null,
                    child: Container(
                      height: DashTouch.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(DashRadius.button),
                        border: Border.all(color: s.ready ? DashColors.warning : theme.slate, width: 2),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          s.ready ? 'Open anyway' : 'Open anyway in ${s.left} s',
                          style: DashText.value(22, color: s.ready ? DashColors.warning : theme.ash),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
