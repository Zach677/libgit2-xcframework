#!/usr/bin/env bash
set -euo pipefail

# Builds every variant of one platform group.
# Usage: ./Script/build-platform.sh <macos|ios> <output_dir>
#        ./Script/build-platform.sh --list

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

PLATFORM_GROUP="${1:-}"
OUTPUT_DIR="${2:-}"

variants_for_group() {
    case "$1" in
    macos) echo "macosx maccatalyst" ;;
    ios) echo "iphoneos iphonesimulator" ;;
    *) return 1 ;;
    esac
}

ALL_GROUPS="macos ios"

if [ "$PLATFORM_GROUP" = "--list" ]; then
    for group in $ALL_GROUPS; do
        variants_for_group "$group"
    done
    exit 0
fi

if [ -z "$PLATFORM_GROUP" ] || [ -z "$OUTPUT_DIR" ]; then
    echo "Usage: $0 <macos|ios> <output_dir>" >&2
    exit 1
fi

if ! VARIANTS=$(variants_for_group "$PLATFORM_GROUP"); then
    echo "[!] unknown platform group: $PLATFORM_GROUP (valid: $ALL_GROUPS)" >&2
    exit 1
fi

./Script/fetch-upstream.sh

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR=$(cd "$OUTPUT_DIR" && pwd)

for variant in $VARIANTS; do
    ./Script/build-variant.sh "$variant" "$OUTPUT_DIR"
done

echo "[*] build complete for $PLATFORM_GROUP"
