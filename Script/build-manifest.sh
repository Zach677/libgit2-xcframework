#!/usr/bin/env bash
set -euo pipefail

# Renders Package.swift from Package.swift.template with the archive checksum and URL.
# Usage: ./Script/build-manifest.sh <xcframework_zip> <download_url>

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

XCFRAMEWORK_ZIP="${1:-}"
DOWNLOAD_URL="${2:-}"

if [ -z "$XCFRAMEWORK_ZIP" ] || [ -z "$DOWNLOAD_URL" ]; then
    echo "Usage: $0 <xcframework_zip> <download_url>" >&2
    exit 1
fi

if [ ! -f "$XCFRAMEWORK_ZIP" ]; then
    echo "[!] $XCFRAMEWORK_ZIP not found" >&2
    exit 1
fi

CHECKSUM=$(shasum -a 256 "$XCFRAMEWORK_ZIP" | awk '{print $1}')

MANIFEST=$(cat Package.swift.template)
MANIFEST=${MANIFEST/__DOWNLOAD_URL__/$DOWNLOAD_URL}
MANIFEST=${MANIFEST/__CHECKSUM__/$CHECKSUM}

if echo "$MANIFEST" | grep -q '__'; then
    echo "[!] Package.swift.template has an unreplaced placeholder:" >&2
    echo "$MANIFEST" | grep -n '__' >&2
    exit 1
fi

echo "$MANIFEST" >Package.swift
echo "[*] wrote Package.swift (checksum=$CHECKSUM)"
