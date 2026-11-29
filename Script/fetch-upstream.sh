#!/usr/bin/env bash
set -euo pipefail

# Shallow-clones the pinned libgit2 commit into build/src/libgit2.

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

# shellcheck disable=SC1091
source ./Upstream.versions

SRC_DIR="$(pwd)/build/src"
mkdir -p "$SRC_DIR"
DIR="$SRC_DIR/libgit2"

if [ ! -d "$DIR/.git" ]; then
    rm -rf "$DIR"
    git init -q "$DIR"
    git -C "$DIR" remote add origin "$LIBGIT2_REPO"
fi

if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$LIBGIT2_REF" ]; then
    echo "[*] libgit2: fetching $LIBGIT2_REF"
    git -C "$DIR" fetch --depth 1 origin "$LIBGIT2_REF" >/dev/null
    git -C "$DIR" checkout -q --force FETCH_HEAD
fi

git -C "$DIR" clean -qfdx
git -C "$DIR" reset -q --hard
echo "[*] libgit2: $(git -C "$DIR" rev-parse HEAD)"
