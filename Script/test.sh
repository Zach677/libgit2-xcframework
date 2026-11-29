#!/usr/bin/env bash
set -euo pipefail

# Builds Clibgit2 for all four Apple destinations and runs Swift tests (including an HTTPS clone).

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

test_build() {
    local scheme="$1" destination="$2"
    echo "[*] building $scheme for $destination (arm64)"
    if command -v xcbeautify >/dev/null 2>&1; then
        xcodebuild -scheme "$scheme" -destination "$destination" ARCHS=arm64 -derivedDataPath DerivedData build | xcbeautify
    else
        xcodebuild -scheme "$scheme" -destination "$destination" ARCHS=arm64 -derivedDataPath DerivedData build
    fi
}

for destination in \
    "generic/platform=macOS" \
    "generic/platform=macOS,variant=Mac Catalyst" \
    "generic/platform=iOS" \
    "generic/platform=iOS Simulator"; do
    test_build "Clibgit2" "$destination"
    test_build "Clibgit2Dynamic" "$destination"
done

echo "[*] running Swift tests (includes HTTPS shallow clone from github.com)"
swift test

echo "[*] done $(basename "$0")"
