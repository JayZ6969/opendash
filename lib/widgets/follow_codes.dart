import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';
import '../state/catalog_state.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'overlays/qr_card_dialog.dart' show QrPainter;

/// Where the project posts its news, as QR codes a phone can scan: drawn
/// where the rider is already reading about OpenDash (Settings → About,
/// What's new), never brought up by itself. Core's; no theme reads it.
class FollowCodes extends ConsumerStatefulWidget {
  const FollowCodes({super.key, required this.from, required this.size, required this.text, required this.muted, this.handles = true});

  /// For the log: `about` or `whats_new`.
  final String from;

  /// The side of each code, its white margin included, in design pixels.
  final double size;

  final Color text;
  final Color muted;

  /// The short name under each label (`@PracticalOverkill`).
  final bool handles;

  static String label(String name) => switch (name) {
        'youtube' => 'YouTube',
        'instagram' => 'Instagram',
        _ => name,
      };

  /// `@name` from a page's address: its last path segment.
  static String handle(String url) {
    final seg = Uri.parse(url).pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? Uri.parse(url).host;
    return seg.startsWith('@') ? seg : '@$seg';
  }

  /// Built once per address: the code does not change while it is shown.
  static final _painters = <String, QrPainter>{};
  static QrPainter painter(String url) => _painters[url] ??= QrPainter(url);

  @override
  ConsumerState<FollowCodes> createState() => _FollowCodesState();
}

class _FollowCodesState extends ConsumerState<FollowCodes> {
  @override
  void initState() {
    super.initState();
    // Once per visit to the page it is on.
    final links = ref.read(followLinksProvider);
    logEvent('follow', 'shown', {'from': widget.from, 'codes': links.keys.toList()});
  }

  @override
  Widget build(BuildContext context) {
    final links = ref.watch(followLinksProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, MapEntry(key: name, value: url)) in links.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 28),
          Column(
            key: ValueKey('follow-${widget.from}-$name'),
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                child: Container(
                  key: ValueKey('follow-${widget.from}-$name-code'),
                  width: widget.size,
                  height: widget.size,
                  padding: EdgeInsets.all(widget.size * 0.08),
                  decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(DashRadius.card)),
                  child: CustomPaint(painter: FollowCodes.painter(url)),
                ),
              ),
              const SizedBox(height: 8),
              Text(FollowCodes.label(name), key: ValueKey('follow-${widget.from}-$name-label'), style: DashText.value(20, color: widget.text)),
              if (widget.handles) ...[
                const SizedBox(height: 2),
                Text(FollowCodes.handle(url), style: DashText.caption(20, color: widget.muted)),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
