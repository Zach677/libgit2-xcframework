#!/usr/bin/env bash
set -euo pipefail

# Builds libgit2 for one xcframework variant.
# Usage: ./Script/build-variant.sh <variant> <output_dir>
#
# Variants: macosx, maccatalyst, iphonesimulator (arm64 + x86_64), iphoneos (arm64).

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi
ROOT_DIR=$(pwd)

VARIANT="${1:-}"
OUTPUT_DIR="${2:-}"

if [ -z "$VARIANT" ] || [ -z "$OUTPUT_DIR" ]; then
    echo "Usage: $0 <variant> <output_dir>" >&2
    exit 1
fi

case "$VARIANT" in
macosx)          SYSTEM_NAME=Darwin SDK=macosx          ARCHS="arm64 x86_64" MIN_VERSION=12.0 ;;
maccatalyst)     SYSTEM_NAME=Darwin SDK=macosx          ARCHS="arm64 x86_64" MIN_VERSION=15.0 ;;
iphoneos)        SYSTEM_NAME=iOS    SDK=iphoneos        ARCHS="arm64"        MIN_VERSION=15.0 ;;
iphonesimulator) SYSTEM_NAME=iOS    SDK=iphonesimulator ARCHS="arm64 x86_64" MIN_VERSION=15.0 ;;
*)
    echo "[!] unknown variant: $VARIANT" >&2
    exit 1
    ;;
esac

# Use POSIX regcomp on iOS, iOS Simulator, and Mac Catalyst so CMake does not
# pick macOS system PCRE or compile bundled PCRE2.
REGEX_ARGS=()
if [ "$SYSTEM_NAME" = "iOS" ] || [ "$VARIANT" = "maccatalyst" ]; then
    REGEX_ARGS=(-DREGEX_BACKEND=regcomp)
fi

SDKROOT=$(xcrun --sdk "$SDK" --show-sdk-path)
SRC_DIR="$ROOT_DIR/build/src"
if [ ! -d "$SRC_DIR/libgit2" ]; then
    echo "[!] missing source: $SRC_DIR/libgit2 (run Script/fetch-upstream.sh)" >&2
    exit 1
fi

if command -v ninja >/dev/null 2>&1; then
    GENERATOR=(-G Ninja)
else
    GENERATOR=(-G "Unix Makefiles")
fi

BEGIN_TIME=$(date +%s)
echo "========================================"
echo "[*] variant: $VARIANT"
echo "[*] system:  $SYSTEM_NAME"
echo "[*] sdk:     $SDK"
echo "[*] archs:   $ARCHS"
echo "[*] min:     $MIN_VERSION"
echo "========================================"

WORK_DIR="$ROOT_DIR/build/work/$VARIANT"
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"

ARCH_PREFIXES=()
for ARCH in $ARCHS; do
    echo "----------------------------------------"
    echo "==> $VARIANT $ARCH"
    echo "----------------------------------------"

    PREFIX="$WORK_DIR/$ARCH"
    TARGET_FLAGS=""
    DEPLOYMENT_ARGS=(-DCMAKE_OSX_DEPLOYMENT_TARGET="$MIN_VERSION")
    if [ "$VARIANT" = "maccatalyst" ]; then
        TARGET_FLAGS=" -target $ARCH-apple-ios$MIN_VERSION-macabi"
        DEPLOYMENT_ARGS=(-DCMAKE_OSX_DEPLOYMENT_TARGET=)
    fi
    rm -rf "$PREFIX"
    mkdir -p "$PREFIX"

    LIBGIT2_ARGS=(
        "${GENERATOR[@]}"
        -DCMAKE_BUILD_TYPE=Release
        -DCMAKE_SYSTEM_NAME="$SYSTEM_NAME"
        -DCMAKE_OSX_SYSROOT="$SDK"
        -DCMAKE_OSX_ARCHITECTURES="$ARCH"
        "${DEPLOYMENT_ARGS[@]}"
        -DCMAKE_INSTALL_PREFIX="$PREFIX"
        -DCMAKE_C_VISIBILITY_PRESET=hidden
        -DCMAKE_C_FLAGS="-ffile-prefix-map=$ROOT_DIR=.$TARGET_FLAGS"
        -DBUILD_SHARED_LIBS=OFF
        -DBUILD_TESTS=OFF
        -DBUILD_CLI=OFF
        -DBUILD_EXAMPLES=OFF
        -DBUILD_FUZZERS=OFF
        -DUSE_HTTPS=SecureTransport
        -DUSE_SHA1=CollisionDetection
        -DUSE_SHA256=CommonCrypto
        -DUSE_SSH=OFF
        -DUSE_NTLMCLIENT=OFF
        -DUSE_GSSAPI=OFF
        -DUSE_HTTP_PARSER=builtin
        -DUSE_BUNDLED_ZLIB=OFF
        -DZLIB_INCLUDE_DIR="$SDKROOT/usr/include"
        -DZLIB_LIBRARY="$SDKROOT/usr/lib/libz.tbd"
        ${REGEX_ARGS[@]+"${REGEX_ARGS[@]}"}
    )

    cmake -S "$SRC_DIR/libgit2" -B "$WORK_DIR/build-libgit2-$ARCH" "${LIBGIT2_ARGS[@]}" \
        >"$WORK_DIR/configure-$ARCH.log" || {
        cat "$WORK_DIR/configure-$ARCH.log"
        exit 1
    }
    sed -n '/-- Enabled features:/,/^-- Configuring done/p' "$WORK_DIR/configure-$ARCH.log"
    cmake --build "$WORK_DIR/build-libgit2-$ARCH" --target install >/dev/null

    ARCH_PREFIXES+=("$PREFIX")
done

DEST="$OUTPUT_DIR/$VARIANT"
rm -rf "$DEST"
mkdir -p "$DEST/lib" "$DEST/include"

LIPO_INPUTS=()
for PREFIX in "${ARCH_PREFIXES[@]}"; do
    LIPO_INPUTS+=("$PREFIX/lib/libgit2.a")
done
lipo -create "${LIPO_INPUTS[@]}" -output "$DEST/lib/libgit2.a"
lipo -info "$DEST/lib/libgit2.a"

cp "${ARCH_PREFIXES[0]}/include/git2.h" "$DEST/include/git2.h"
cp -R "${ARCH_PREFIXES[0]}/include/git2" "$DEST/include/git2"

# Rewrite "git2/..." includes under include/git2/ to relative paths so Clang
# builds the framework module cleanly without an extra header search root.
find "$DEST/include/git2" -name '*.h' | while IFS= read -r header; do
    relative=${header#"$DEST/include/git2/"}
    up=""
    depth=$(echo "$relative" | tr -cd '/' | wc -c | tr -d ' ')
    while [ "$depth" -gt 0 ]; do
        up="../$up"
        depth=$((depth - 1))
    done
    sed -i '' -E "s|^(#[[:space:]]*include[[:space:]]*)\"git2/|\1\"$up|" "$header"
done
if grep -rEn '^#[[:space:]]*include[[:space:]]*"git2/' "$DEST/include/git2"; then
    echo "[!] git2/-prefixed includes remain under include/git2" >&2
    exit 1
fi

cat >"$DEST/include/module.modulemap" <<'MODULEMAP'
module libgit2 {
    header "git2.h"
    link "z"
    link "iconv"
    link framework "CoreFoundation"
    link framework "Security"
    export *
}
MODULEMAP

mkdir -p "$DEST/licenses"
cp "$SRC_DIR/libgit2/COPYING" "$DEST/licenses/libgit2-COPYING.txt"
cp "$SRC_DIR/libgit2/deps/llhttp/LICENSE-MIT" "$DEST/licenses/llhttp-LICENSE-MIT.txt"

rm -rf "$WORK_DIR"
ELAPSED_TIME=$(($(date +%s) - BEGIN_TIME))
echo "[*] $VARIANT finished in ${ELAPSED_TIME}s"
