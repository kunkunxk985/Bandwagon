#!/usr/bin/env bash
# Lint: no hardcoded colours outside the token file.
#
# Theme.swift owns every literal colour. Views must use Theme tokens, or the
# semantic system colours (Color.clear/white/primary/secondary), whose values
# come from the system. Three carve-outs, all measured on main:
# - Color.white is allowed only in ClientDetailSheet.swift: the QR code must
#   stay dark-on-white so a phone camera reads it in dark mode too.
# - Color.white is allowed in SharedComponents.swift: today the only uses are
#   the BrandMark ring (white glyph on the accent tile, matching the app
#   icon). It used to live in Theme.swift (exempt); the S1 split moved it
#   out, so the exemption moved with it.
# - .secondary / .tertiary are NOT banned here: 30+ existing uses predate the
#   token migration (notably ClientDetailSheet), so a ban would fail on main.
#   That migration gap is recorded in the text audit, not in this lint.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"
fail=0

check() { # check <label> <grep pattern...>
    local label="$1"; shift
    local hits
    hits=$(grep -rn --include='*.swift' "$@" Sources/Bandwagon/Views/ 2>/dev/null \
        | grep -v "Views/DesignSystem/Theme.swift" || true)
    if [[ -n "$hits" ]]; then
        printf 'FAIL %s\n%s\n' "$label" "$hits"
        fail=1
    fi
}

# Color( initialisers with explicit values (none exist outside Theme.swift today).
check "hardcoded Color( initialiser in Views" -E 'Color\('
# Hex colour literals (none exist outside Theme.swift today).
check "hardcoded hex colour in Views" -E '0x[0-9A-Fa-f]{6}'
# Color.white outside the QR code and the brand mark.
white=$(grep -rn --include='*.swift' 'Color\.white' Sources/Bandwagon/Views/ \
    | grep -v "Views/DesignSystem/Theme.swift" \
    | grep -v "Pages/ClientDetailSheet.swift" \
    | grep -v "Views/DesignSystem/SharedComponents.swift" || true)
if [[ -n "$white" ]]; then
    printf 'FAIL Color.white outside the QR code and the brand mark\n%s\n' "$white"
    fail=1
fi

exit "$fail"
