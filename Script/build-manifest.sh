#!/usr/bin/env bash
set -euo pipefail

# Renders Package.swift from Package.swift.template.
# Usage:
#   ./Script/build-manifest.sh <xcframework_zip> <download_url>
#   ./Script/build-manifest.sh --local [relative_xcframework_path]

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

if [ "${1:-}" = "--local" ]; then
    LOCAL_PATH="${2:-BinaryTarget/libgit2.xcframework}"
    if [ ! -d "$LOCAL_PATH" ]; then
        echo "[!] $LOCAL_PATH not found" >&2
        exit 1
    fi
    BINARY_TARGET=".binaryTarget(name: \"libgit2\", path: \"$LOCAL_PATH\")"
    LABEL="local=$LOCAL_PATH"
else
    XCFRAMEWORK_ZIP="${1:-}"
    DOWNLOAD_URL="${2:-}"

    if [ -z "$XCFRAMEWORK_ZIP" ] || [ -z "$DOWNLOAD_URL" ]; then
        echo "Usage: $0 <xcframework_zip> <download_url> | --local [path]" >&2
        exit 1
    fi

    if [ ! -f "$XCFRAMEWORK_ZIP" ]; then
        echo "[!] $XCFRAMEWORK_ZIP not found" >&2
        exit 1
    fi

    CHECKSUM=$(shasum -a 256 "$XCFRAMEWORK_ZIP" | awk '{print $1}')
    BINARY_TARGET=$(cat <<EOF
.binaryTarget(
            name: "libgit2",
            url: "$DOWNLOAD_URL",
            checksum: "$CHECKSUM"
        )
EOF
)
    LABEL="checksum=$CHECKSUM"
fi

MANIFEST=$(cat Package.swift.template)
MANIFEST=${MANIFEST/__BINARY_TARGET__/$BINARY_TARGET}

if echo "$MANIFEST" | grep -q '__'; then
    echo "[!] Package.swift.template has an unreplaced placeholder:" >&2
    echo "$MANIFEST" | grep -n '__' >&2
    exit 1
fi

printf '%s\n' "$MANIFEST" >Package.swift
echo "[*] wrote Package.swift ($LABEL)"
