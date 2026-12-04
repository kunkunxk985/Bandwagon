#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"
# shellcheck source=xcode-env.sh
source "$ROOT_DIR/scripts/xcode-env.sh"
xcode_env
SWIFTC="$(xcrun --find swiftc)"
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
ARGS=(-swift-version 6 -sdk "$SDKROOT" -target arm64-apple-macosx15.0)
# @Observable is an external macro. SwiftPM injects the plugin path itself, but a
# bare swiftc invocation does not, and fails with "ObservationMacros ... malformed
# response" on every file that uses it. Point at the toolchain's plugin directory.
PLUGINS="$(cd "$(dirname "$SWIFTC")/../lib/swift/host/plugins" 2>/dev/null && pwd || true)"
if [[ -n "$PLUGINS" && -d "$PLUGINS" ]]; then
  ARGS+=(-plugin-path "$PLUGINS")
fi
COMMON=(Sources/Bandwagon/Services/*.swift Sources/Bandwagon/Models/*.swift)
"$SWIFTC" "${ARGS[@]}" "${COMMON[@]}" Tests/HTTPRegression.swift -o "$OUT/http"
python3 Tests/http_fixture.py "$OUT/http"
"$SWIFTC" "${ARGS[@]}" "${COMMON[@]}" Tests/StateRegression.swift -o "$OUT/state"
"$OUT/state"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Models/APIModels.swift \
  Tests/UsagePolicyRegression.swift -o "$OUT/usage-policy-regression"
"$OUT/usage-policy-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Views/Components/RomanCredentialField.swift \
  Tests/InputPolicyRegression.swift -o "$OUT/input-policy-regression"
"$OUT/input-policy-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Services/*.swift \
  Sources/Bandwagon/Models/*.swift \
  Tests/TrafficChartRegression.swift -o "$OUT/traffic-chart-regression"
"$OUT/traffic-chart-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Models/APIModels.swift \
  Sources/Bandwagon/Models/TrafficChartData.swift \
  Sources/Bandwagon/Models/TrafficForecast.swift \
  Tests/ForecastRegression.swift -o "$OUT/forecast-regression"
"$OUT/forecast-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Services/ProxyDiagnosis.swift \
  Sources/Bandwagon/Services/BWHClient.swift \
  Sources/Bandwagon/Services/JSONValue.swift \
  Sources/Bandwagon/Services/SecureURLPolicy.swift \
  Sources/Bandwagon/Services/SettingsStore.swift \
  Sources/Bandwagon/Services/KeychainCredentialStore.swift \
  Sources/Bandwagon/Services/CredentialBridgeClient.swift \
  Sources/Bandwagon/Models/*.swift \
  Tests/ProxyDiagnosisRegression.swift -o "$OUT/proxy-diagnosis-regression"
"$OUT/proxy-diagnosis-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Tests/SecurityRegression.swift -o "$OUT/security-regression"
"$OUT/security-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Tests/UICompositionRegression.swift -o "$OUT/ui-composition-regression"
"$OUT/ui-composition-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Views/Pages/ClientColumnShare.swift \
  Tests/ClientColumnRegression.swift -o "$OUT/client-column-regression"
"$OUT/client-column-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Sources/Bandwagon/Services/ReleaseUpdateClient.swift \
  Sources/Bandwagon/Services/AppUpdateInstaller.swift \
  Tests/ReleaseUpdateRegression.swift -o "$OUT/release-update-regression"
"$OUT/release-update-regression"

"$SWIFTC" "${ARGS[@]}" -parse-as-library \
  Tests/SettingsPersistenceRegression.swift -o "$OUT/settings-persistence-regression"
"$OUT/settings-persistence-regression"

# Full typecheck of every app source. The regression binaries above only cover
# slices, so a SwiftUI edit no test touches would otherwise fail only on the
# user's Mac. Typecheck only: no binary, no run.
# shellcheck disable=SC2207
ALL_SOURCES=($(find Sources/Bandwagon -name '*.swift' | sort))
"$SWIFTC" "${ARGS[@]}" -parse-as-library -typecheck "${ALL_SOURCES[@]}"

# fetch-fonts.sh must keep working end to end: download both Fontshare kits
# into a scratch dir and check the TTFs land with valid TrueType magic bytes.
# Network is available on CI; a failure here fails the suite loudly instead of
# shipping an app that silently falls back to the system font.
bash scripts/fetch-fonts.sh "$OUT/fonts"
python3 - "$OUT/fonts/Satoshi-Variable.ttf" "$OUT/fonts/ClashDisplay-Variable.ttf" << 'PYEOF'
import sys
for path in sys.argv[1:]:
    with open(path, 'rb') as f:
        magic = f.read(4)
    assert magic == b'\x00\x01\x00\x00', f'{path}: not a TrueType font'
PYEOF

# Credential bridge: wire format, digest pinning, ACL partitions, and the deployed
# helper's refusal of unsigned callers. This is the chain that keeps stored
# credentials readable across app re-signing, so it belongs in the default suite.
bash "$(dirname "$0")/test-credential-bridge.sh"

