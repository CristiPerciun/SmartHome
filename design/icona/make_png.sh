#!/bin/sh
# Rigenera le immagini dell'icona dell'app da gen_icons.py: sh design/icona/make_png.sh [a|b|c|d] (di base la a,
# l'icona scelta). Disegna con Edge senza finestra (Windows, Git Bash) e riduce con Pillow. Scrive in casa_app/web:
# - icons/Icon-192.png e Icon-512.png a tutta superficie: iOS arrotonda gli angoli da sé, e angoli trasparenti
#   su iPhone diventerebbero neri (Icon-192 è anche l'apple-touch-icon);
# - icons/Icon-maskable-192.png e Icon-maskable-512.png con il disegno dentro il cerchio sicuro di Android;
# - favicon.png a 32 px, con gli angoli arrotondati.
# Rifà anche svg/, le quattro proposte come nel canvas.
set -e
n=${1:-a}
cd "$(dirname "$0")"
EDGE="/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
tmp=$(mktemp -d)
W=$(cygpath -w "$tmp")
python gen_icons.py svg 1.1
python gen_icons.py "$tmp/mask" 0.9
for v in full mask; do
  src=svg/$n.svg
  [ $v = mask ] && src="$tmp/mask/$n.svg"
  "$EDGE" --headless=new --disable-gpu --hide-scrollbars --user-data-dir="$W\\edge" --window-size=1024,1024 \
    --screenshot="$W\\$v.png" "file:///$(cygpath -m "$(realpath "$src")")" >/dev/null 2>&1
done
python - "$tmp" ../../casa_app/web <<'PY'
import sys
from PIL import Image, ImageDraw

tmp, web = sys.argv[1], sys.argv[2]
full = Image.open(f'{tmp}/full.png').convert('RGB')
mask = Image.open(f'{tmp}/mask.png').convert('RGB')
for size in (512, 192):
    full.resize((size, size), Image.LANCZOS).save(f'{web}/icons/Icon-{size}.png', optimize=True)
    mask.resize((size, size), Image.LANCZOS).save(f'{web}/icons/Icon-maskable-{size}.png', optimize=True)
big = full.resize((256, 256), Image.LANCZOS).convert('RGBA')
corners = Image.new('L', (256, 256), 0)
ImageDraw.Draw(corners).rounded_rectangle((0, 0, 255, 255), radius=58, fill=255)
big.putalpha(corners)
big.resize((32, 32), Image.LANCZOS).save(f'{web}/favicon.png', optimize=True)
print('icone scritte in casa_app/web')
PY
rm -rf "$tmp"
