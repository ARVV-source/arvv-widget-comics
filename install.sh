#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Installs or updates the widget. Safe to run many times. Does not move what you already placed.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$here"

# Compile po/<lang>.po into <locale_dir>/<lang>/LC_MESSAGES/<domain>.mo (no gettext needed).
# Usage: compile_translations PO_DIR LOCALE_DIR DOMAIN
compile_translations() {
  python3 - "$1" "$2" "$3" <<'PY'
import ast, pathlib, struct, sys
po_dir, locale_dir, domain = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
def parse(path):
    entries, cur, key, fuzzy = {}, {}, None, False
    def flush():
        nonlocal cur, fuzzy
        if 'msgid' in cur and not fuzzy:
            mid = cur['msgid']
            if 'msgctxt' in cur: mid = cur['msgctxt'] + '\x04' + mid
            if 'msgid_plural' in cur:
                mid += '\0' + cur['msgid_plural']
                strs = [cur[k] for k in sorted(k for k in cur if k.startswith('msgstr['))]
                text = '\0'.join(strs)
            else:
                text = cur.get('msgstr', '')
            if text.replace('\0', '') or mid == '':
                entries[mid] = text
        cur, fuzzy = {}, False
    for line in path.read_text(encoding='utf-8').splitlines() + ['']:
        line = line.strip()
        if not line:
            flush(); key = None; continue
        if line.startswith('#,') and 'fuzzy' in line: fuzzy = True
        if line.startswith('#'): continue
        if line.startswith('"'):
            cur[key] += ast.literal_eval(line); continue
        key, _, value = line.partition(' ')
        if key in cur: flush()
        cur[key] = ast.literal_eval(value)
    return entries
for po in sorted(po_dir.glob('*.po')):
    entries = parse(po)
    keys = sorted(entries)
    ids = [k.encode() for k in keys]; strs = [entries[k].encode() for k in keys]
    n = len(keys); start = 28 + 16 * n
    table_ids, table_strs, data, offset = [], [], b'', start
    for b in ids: table_ids += [len(b), offset]; data += b + b'\0'; offset += len(b) + 1
    for b in strs: table_strs += [len(b), offset]; data += b + b'\0'; offset += len(b) + 1
    out = struct.pack('<7I', 0x950412de, 0, n, 28, 28 + 8 * n, 0, 0)
    out += struct.pack(f'<{2*n}I', *table_ids) + struct.pack(f'<{2*n}I', *table_strs) + data
    target = locale_dir / po.stem / 'LC_MESSAGES' / f'{domain}.mo'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(out)
PY
}

compile_translations "$here/po" "$here/package/contents/locale" plasma_applet_terreverte.widget.comics

target=${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/terreverte.widget.comics
updated=no
if [[ ! -d $target ]]; then
  kpackagetool6 -t Plasma/Applet -i package
elif ! diff -rq package "$target" >/dev/null; then
  kpackagetool6 -t Plasma/Applet -u package; updated=yes
fi
echo "Widget: $(qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat widget.js)")"
if [[ $updated == yes ]]; then
  echo "To see the changes: systemctl --user restart plasma-plasmashell"
fi
