import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/services/platform_service.dart';
import 'package:opendash/state/apps_sheet_state.dart';

void main() {
  final maps = appCatalog.firstWhere((a) => a.id == 'maps');

  test('groups: ride apps, audio apps, the rest', () {
    expect(groupOf(InstalledApp(package: maps.package, label: 'Maps'), maps), AppsGroup.ride);
    expect(groupOf(const InstalledApp(package: 'org.vlc', label: 'VLC', audio: true), null), AppsGroup.music);
    expect(groupOf(const InstalledApp(package: 'org.x', label: 'X'), null), AppsGroup.tools);
  });

  test('a search looks in every group; a group shows its own', () {
    const apps = [
      SheetApp(id: 'a', label: 'Alpha', group: AppsGroup.music),
      SheetApp(id: 'b', label: 'Beta', group: AppsGroup.tools),
    ];
    expect(shownIn(apps, AppsGroup.ride, 'alp').map((a) => a.id), ['a']);
    expect(shownIn(apps, AppsGroup.tools, '').map((a) => a.id), ['b']);
    expect(shownIn(apps, AppsGroup.all, '').length, 2);
  });
}
