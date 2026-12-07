#!/usr/bin/env bash
# Linux pre-push check for Bandwagon (kunkunxk985/Bandwagon).
#
# The VM has no Xcode, so scripts/test.sh cannot run here. This script runs
# the subset of the regression suite that the Linux Swift toolchain can
# build: tests that only import Foundation, plus the pure-Foundation
# sources they bundle. It mirrors the swiftc invocations in test.sh
# (same -swift-version 6, same -parse-as-library, same source lists),
# just without the macOS -target/-sdk.
#
# What it catches: type errors in the test files themselves (PR #38:
# a duplicate `let trafficChart` in UICompositionRegression.swift) and
# assertion failures in those 10 tests (PR #38 again: an OverviewView
# comment tripping a string assertion), plus a bad Package.swift manifest
# (5.1.0 release failed 26s in because the floor went to .macOS(.v26)
# while swift-tools-version stayed at 6.0; `v26` needs PackageDescription
# 6.2). What it does NOT catch: anything in the other 9 tests (they bundle
# AppKit/SwiftUI/Security/Darwin sources), and the full Sources/ typecheck.
# CI on macos-26 remains the only full gate; this is a pre-push filter,
# not a replacement.
#
# Toolchain: ~/workspace/swift (Swift 6.2, installed 2026-12-07).
# Override with SWIFTC=/path/to/swiftc.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"
SWIFTC="${SWIFTC:-$ROOT_DIR/../swift/usr/bin/swiftc}"
SWIFT="${SWIFT:-$ROOT_DIR/../swift/usr/bin/swift}"
if [[ ! -x "$SWIFTC" ]]; then
  echo "test-linux.sh: no Swift toolchain at $SWIFTC" >&2
  echo "Install it first (see ~/workspace/swift, Swift 6.2 for Ubuntu 24.04)," >&2
  echo "or set SWIFTC to a swiftc binary." >&2
  exit 2
fi
echo "Using swiftc: $SWIFTC"
"$SWIFTC" --version | head -1

# Manifest check: evaluate Package.swift the way `swift build` does.
# CI never reads the manifest (test.sh compiles files directly), so a
# tools-version/platform mismatch only surfaced in the release workflow.
echo "--- manifest"
if "$SWIFT" package dump-package > /dev/null; then
  echo "PASS manifest"
else
  echo "FAIL manifest"
  exit 1
fi
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
ARGS=(-swift-version 6 -parse-as-library)

# The VM shell runs with umask 0007, so a fresh checkout lands scripts at
# 0770/0660 instead of 0755/0644. ExecBitRegression reads on-disk modes and
# requires exactly 0755, so restore the modes git records before running.
# This changes no tracked content: git only stores the exec bit, and
# `git status` stays clean.
git ls-files -s scripts/ | while read -r mode _ _ path; do
  case "$mode" in
    100755) chmod 755 "$path" || true ;;
    100644) chmod 644 "$path" || true ;;
  esac
done

declare -a PASSED=()
declare -a FAILED=()

# run_test <name> <swift files...>: compile, run, record PASS/FAIL.
# The compile and the run are both guarded by `if` so a failure records
# instead of aborting the script under `set -e`.
run_test() {
  local name="$1"; shift
  echo "--- $name"
  if "$SWIFTC" "${ARGS[@]}" "$@" -o "$OUT/$name" && "$OUT/$name"; then
    echo "PASS $name"
    PASSED+=("$name")
  else
    echo "FAIL $name"
    FAILED+=("$name")
  fi
}

run_test usage-policy \
  Sources/Bandwagon/Models/APIModels.swift \
  Tests/UsagePolicyRegression.swift

run_test forecast \
  Sources/Bandwagon/Models/APIModels.swift \
  Sources/Bandwagon/Models/TrafficChartData.swift \
  Sources/Bandwagon/Models/TrafficForecast.swift \
  Tests/ForecastRegression.swift

run_test ui-composition \
  Tests/UICompositionRegression.swift

run_test client-column \
  Sources/Bandwagon/Views/Pages/ClientColumnShare.swift \
  Tests/ClientColumnRegression.swift

run_test contrast \
  Tests/ContrastRegression.swift

run_test exec-bit \
  Tests/ExecBitRegression.swift

run_test build-config \
  Tests/BuildConfigRegression.swift

run_test onboarding \
  Tests/OnboardingRegression.swift

run_test interaction \
  Sources/Bandwagon/Views/Pages/ClientColumnShare.swift \
  Tests/InteractionRegression.swift

run_test settings-persistence \
  Tests/SettingsPersistenceRegression.swift

echo
echo "Linux suite: ${#PASSED[@]} passed, ${#FAILED[@]} failed (of 10)"
if [[ ${#FAILED[@]} -gt 0 ]]; then
  printf 'FAILED: %s\n' "${FAILED[@]}"
  exit 1
fi
echo "All 10 Linux-feasible regression tests passed."
