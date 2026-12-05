import 'package:material_ui/material_ui.dart';

import '../../services/analytics_logger.dart';
import '../../theme/tokens.dart';
import '../../state/app_surface.dart';

/// SPIKE (spike/overlay-engine): stands in for `AppsSheet` while the engine
/// draws in the overlay window. Laid out on the 1280x768 design canvas.
class AppsSheetSpike extends StatelessWidget {
  const AppsSheetSpike({super.key});

  static const _tiles = ['Maps', 'Music', 'Phone', 'Store', 'Files', 'Camera'];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        child: SizedBox(
          width: 1280,
          height: 768,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              key: const ValueKey('apps_sheet_spike'),
              width: 1120,
              height: 520,
              margin: const EdgeInsets.only(bottom: 24),
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: const Color(0xE6101418),
                borderRadius: BorderRadius.circular(32),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Apps', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 24),
                      // Proves frames keep coming while the sheet is up.
                      const SizedBox(width: 32, height: 32, child: CircularProgressIndicator(strokeWidth: 4)),
                      const Spacer(),
                      SizedBox(
                        height: 64,
                        child: FilledButton(
                          key: const ValueKey('apps_sheet_spike_close'),
                          onPressed: () {
                            uiTap('apps_sheet_close');
                            closeAppsOverlay();
                          },
                          child: const Text('Close', style: TextStyle(fontSize: 24)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Wrap(
                    spacing: 32,
                    runSpacing: 32,
                    children: [
                      for (final t in _tiles)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(color: const Color(0xFF2A3440), borderRadius: BorderRadius.circular(DashRadius.button)),
                            ),
                            const SizedBox(height: 8),
                            Text(t, style: const TextStyle(color: Colors.white, fontSize: 22)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
