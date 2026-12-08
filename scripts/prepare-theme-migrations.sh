#!/usr/bin/env bash
# Build the offline compatibility packs from the themes repository. The
# generated files are included in OpenDash releases only to migrate saved
# profile choices; the themes repository remains their source of truth.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
THEMES_DIR="${1:-${OPENDASH_THEMES_DIR:-$ROOT/../opendash-themes}}"
PACKS_DIR="$THEMES_DIR/build/packs"
OUT="$ROOT/assets/theme-migrations"

if [[ ! -d "$PACKS_DIR" ]]; then
  echo "Theme packs are not assembled at $PACKS_DIR. Run dart pub get and dart run bin/gallery.dart assemble in $THEMES_DIR/tool first." >&2
  exit 1
fi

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
