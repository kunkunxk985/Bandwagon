#!/usr/bin/env bash
# Fetches the Fontshare kits for the bundled UI fonts (Satoshi, Clash Display)
# and extracts the two variable TTFs plus their licences into $1.
#
# The font files are NOT committed to the repo: the ITF Free Font License
# forbids redistributing the files themselves, so the build downloads them
# from Fontshare at packaging time instead (see scripts/package-app.sh).
# If the download or the extraction fails, this script fails loudly — the
# app must never ship silently falling back to the system font.
#
# Usage: bash scripts/fetch-fonts.sh [out-dir]   (default: .build/fonts)
set -euo pipefail

OUT="${1:-.build/fonts}"
mkdir -p "$OUT"

SATOSHI_TTF="$OUT/Satoshi-Variable.ttf"
CLASH_TTF="$OUT/ClashDisplay-Variable.ttf"

# A file is good when it starts with the TrueType magic bytes 00 01 00 00.
fonts_ok() {
    python3 - "$SATOSHI_TTF" "$CLASH_TTF" << 'PYEOF' 2>/dev/null
import sys
for path in sys.argv[1:]:
    try:
        with open(path, 'rb') as f:
            magic = f.read(4)
    except OSError:
        sys.exit(1)
    if magic != b'\x00\x01\x00\x00':
        sys.exit(1)
PYEOF
}

if [[ -f "$SATOSHI_TTF" && -f "$CLASH_TTF" ]] && fonts_ok; then
    echo "Fonts already present in $OUT, skipping download."
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

curl -fsSL --retry 3 -o "$WORK/satoshi.zip" \
    "https://api.fontshare.com/v2/fonts/download/satoshi"
curl -fsSL --retry 3 -o "$WORK/clash-display.zip" \
    "https://api.fontshare.com/v2/fonts/download/clash-display"

unzip -p "$WORK/satoshi.zip" \
    "Satoshi_Complete/Fonts/TTF/Satoshi-Variable.ttf" > "$SATOSHI_TTF"
unzip -p "$WORK/satoshi.zip" \
    "Satoshi_Complete/License/FFL.txt" > "$OUT/FFL-Satoshi.txt"
unzip -p "$WORK/clash-display.zip" \
    "ClashDisplay_Complete/Fonts/TTF/ClashDisplay-Variable.ttf" > "$CLASH_TTF"
unzip -p "$WORK/clash-display.zip" \
    "ClashDisplay_Complete/License/FFL.txt" > "$OUT/FFL-ClashDisplay.txt"

fonts_ok || { echo "fetch-fonts: downloaded files failed the TrueType check" >&2; exit 1; }
echo "Fonts fetched into $OUT."
