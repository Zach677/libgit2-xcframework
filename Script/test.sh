#!/usr/bin/env bash
set -euo pipefail

# Builds Clibgit2 and Clibgit2Dynamic for all four Apple destinations and runs Swift tests
# (including an HTTPS shallow clone). When BinaryTarget/libgit2.xcframework is present,
# temporarily points Package.swift at it so Xcode's manifest sandbox always loads the local
# archive cleanly, then restores Package.swift on exit.

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

MANIFEST_BACKUP=""
cleanup() {
    if [ -n "$MANIFEST_BACKUP" ] && [ -f "$MANIFEST_BACKUP" ]; then
        mv "$MANIFEST_BACKUP" Package.swift
    fi
}
trap cleanup EXIT

if [ -d "BinaryTarget/libgit2.xcframework" ]; then
    MANIFEST_BACKUP=$(mktemp)
    cp Package.swift "$MANIFEST_BACKUP"
    ./Script/build-manifest.sh --local BinaryTarget/libgit2.xcframework
fi

test_build() {
    local scheme="$1" destination="$2" log_file status=0
    echo "[*] building $scheme for $destination (arm64)"
    log_file=$(mktemp)
    xcodebuild -scheme "$scheme" -destination "$destination" ARCHS=arm64 -derivedDataPath DerivedData build >"$log_file" 2>&1 || status=$?
    if [ "$status" -ne 0 ]; then
        echo "[!] xcodebuild failed ($status) for $scheme / $destination:" >&2
        tail -n 100 "$log_file" >&2
        rm -f "$log_file"
        exit "$status"
    fi
    if command -v xcbeautify >/dev/null 2>&1; then
        xcbeautify <"$log_file"
    else
        tail -n 20 "$log_file"
    fi
    rm -f "$log_file"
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
