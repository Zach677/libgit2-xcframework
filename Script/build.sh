#!/usr/bin/env bash
set -euo pipefail

# Full local build: all four slices, merged xcframework, and rendered Package.swift.
# Usage: ./Script/build.sh [download_url]

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

# shellcheck disable=SC1091
source ./Upstream.versions

if [ -n "${1:-}" ]; then
    DOWNLOAD_URL="$1"
else
    ORIGIN_URL=$(git config --get remote.origin.url 2>/dev/null || true)
    if [ -n "$ORIGIN_URL" ]; then
        REPO_SLUG=$(echo "$ORIGIN_URL" |
            sed -E 's#(git@github.com:|https://github.com/|git://github.com/)([^/?]+/[^/.?]+)(\.git)?/?(\?.*)?$#\2#')
        STORAGE_TAG=$(./Script/next-tag.sh upstream)
    else
        REPO_SLUG="Zach677/libgit2-xcframework"
        STORAGE_TAG="upstream.${LIBGIT2_REF:0:12}.1"
        echo "[*] warning: no remote.origin.url, using local placeholder tag $STORAGE_TAG"
    fi
    DOWNLOAD_URL="https://github.com/$REPO_SLUG/releases/download/$STORAGE_TAG/libgit2.xcframework.zip"
fi

ARTIFACTS_DIR="$(pwd)/build/dest"
XCFRAMEWORK_ZIP="$(pwd)/build/libgit2.xcframework.zip"
rm -rf "$ARTIFACTS_DIR" "$XCFRAMEWORK_ZIP"
mkdir -p "$ARTIFACTS_DIR"

echo "[*] libgit2 $LIBGIT2_VERSION ($LIBGIT2_REF)"
echo "[*] manifest download url: $DOWNLOAD_URL"

./Script/build-platform.sh macos "$ARTIFACTS_DIR"
./Script/build-platform.sh ios "$ARTIFACTS_DIR"

./Script/merge-xcframework.sh "$ARTIFACTS_DIR" "$XCFRAMEWORK_ZIP"
./Script/build-manifest.sh "$XCFRAMEWORK_ZIP" "$DOWNLOAD_URL"

echo "[*] done $(basename "$0")"
