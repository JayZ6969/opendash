#!/usr/bin/env bash
# Build the bundled Classic system pack and offline compatibility packs from
# the themes repository. Gallery migration files preserve saved choices from
# older app builds; Classic is loaded as the dashboard's system theme.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
THEMES_DIR="${1:-${OPENDASH_THEMES_DIR:-$ROOT/../opendash-themes}}"
PACKS_DIR="$THEMES_DIR/build/packs"
OUT="$ROOT/assets/theme-migrations"
SYSTEM_SOURCE="$THEMES_DIR/system/classic/pack.json"
SYSTEM_OUT="$ROOT/assets/system/classic.odtheme"

if [[ ! -d "$PACKS_DIR" ]]; then
  echo "Theme packs are not assembled at $PACKS_DIR. Run dart pub get and dart run bin/gallery.dart assemble in $THEMES_DIR/tool first." >&2
  exit 1
fi

if [[ ! -s "$SYSTEM_SOURCE" ]]; then
  echo "Missing bundled Classic source at $SYSTEM_SOURCE" >&2
  exit 1
fi

python3 - "$SYSTEM_SOURCE" <<'PY'
import json
import sys

with open(sys.argv[1], encoding='utf-8') as source:
    pack = json.load(source)

parts = {
    'speedDial', 'powerBar', 'stateWordmark', 'modeLadder',
    'leftKeys', 'resumeProjection', 'widgetPages', 'tripStrip',
}
elements = pack.get('dash', {}).get('elements', [])
if pack.get('format') != 1 or pack.get('id') != 'classic' or pack.get('name') != 'Classic':
    raise SystemExit('The bundled system pack must be format 1, id classic, name Classic.')
if len(elements) != len(parts) or {e.get('name') for e in elements if e.get('kind') == 'classic'} != parts:
    raise SystemExit('Classic needs one system part each: ' + ', '.join(sorted(parts)))
if pack.get('assets') or pack.get('ownPicture') is not True:
    raise SystemExit('Classic has no pack artwork and keeps its rider picture option.')
if not 1 <= len(pack.get('palettes', [])) <= 9:
    raise SystemExit('Classic needs 1 to 9 palettes.')
PY

mkdir -p "$(dirname "$SYSTEM_OUT")"
cp "$SYSTEM_SOURCE" "$SYSTEM_OUT"

mkdir -p "$OUT"
python3 - "$PACKS_DIR" "$OUT" <<'PY'
import glob
import hashlib
import json
import os
import sys

packs_dir, out = sys.argv[1:]
ids = ['apex', 'pulse', 'ember', 'blades', 'ribbon', 'terrain', 'cockpit']
manifest = {'version': 1, 'themes': {}}

for theme_id in ids:
    choices = []
    for path in glob.glob(os.path.join(packs_dir, theme_id + '-*.odtheme')):
        try:
            with open(path, 'rb') as source:
                data = source.read()
            pack = json.loads(data)
        except (OSError, ValueError):
            continue
        if pack.get('id') == theme_id and isinstance(pack.get('version'), int):
            choices.append((pack['version'], data, pack))
    if not choices:
        raise SystemExit(f'Missing assembled gallery pack for {theme_id}')
    version, data, pack = max(choices, key=lambda item: item[0])
    if pack.get('assets'):
        raise SystemExit(f'{theme_id} has assets; migration bootstrap currently expects data-only packs')
    target = os.path.join(out, theme_id + '.odtheme')
    with open(target, 'wb') as dest:
        dest.write(data)
    manifest['themes'][theme_id] = {
        'version': version,
        'sha256': hashlib.sha256(data).hexdigest(),
    }

with open(os.path.join(out, 'manifest.json'), 'w', encoding='utf-8') as dest:
    json.dump(manifest, dest, sort_keys=True, separators=(',', ':'))
    dest.write('\n')
PY
