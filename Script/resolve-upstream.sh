#!/usr/bin/env bash
set -euo pipefail

# Resolves the libgit2 version to the commit to build from.
#
#   ./Script/resolve-upstream.sh                 the pin in Upstream.versions
#   ./Script/resolve-upstream.sh latest          newest release in the pinned major.minor series
#   ./Script/resolve-upstream.sh latest --write  also update Upstream.versions

cd "$(dirname "$0")/.."
if [ ! -f .root ]; then
    echo "[!] Repository root not found." >&2
    exit 1
fi

# shellcheck disable=SC1091
source ./Upstream.versions

REQUESTED=""
WRITE=0
for arg in "$@"; do
    case "$arg" in
    --write) WRITE=1 ;;
    *) REQUESTED="$arg" ;;
    esac
done

if [ -n "$REQUESTED" ] && [ "$REQUESTED" != "latest" ]; then
    echo "[!] Only 'latest' is supported. Edit Upstream.versions to pin a specific version." >&2
    exit 1
fi

remote_tags() {
    git ls-remote --tags "$LIBGIT2_REPO"
}

latest_in_series() {
    local tags="$1" series
    series=$(echo "$LIBGIT2_VERSION" | cut -d. -f1-2)
    echo "$tags" |
        sed -n "s|.*refs/tags/v\(${series//./\\.}\.[0-9][0-9]*\)$|\1|p" |
        sort -t. -k3,3n | tail -1
}

commit_for_version() {
    local tags="$1" version="$2" ref
    ref=$(echo "$tags" | awk -v t="refs/tags/v$version^{}" '$2 == t { print $1 }')
    if [ -z "$ref" ]; then
        ref=$(echo "$tags" | awk -v t="refs/tags/v$version" '$2 == t { print $1 }')
    fi
    if [ -z "$ref" ]; then
        echo "[!] v$version was not found on $LIBGIT2_REPO." >&2
        return 1
    fi
    echo "$ref"
}

VERSION="$LIBGIT2_VERSION"
REF="$LIBGIT2_REF"

if [ "$REQUESTED" = "latest" ]; then
    TAGS=$(remote_tags)
    VERSION=$(latest_in_series "$TAGS")
    if [ -z "$VERSION" ]; then
        echo "[!] No release of the ${LIBGIT2_VERSION%.*} series found on $LIBGIT2_REPO." >&2
        exit 1
    fi
    REF=$(commit_for_version "$TAGS" "$VERSION")
fi

echo "LIBGIT2_VERSION=$VERSION"
echo "LIBGIT2_REF=$REF"

if [ "$WRITE" -eq 1 ]; then
    sed -e "s|^LIBGIT2_VERSION=.*|LIBGIT2_VERSION=$VERSION|" \
        -e "s|^LIBGIT2_REF=.*|LIBGIT2_REF=$REF|" \
        Upstream.versions >Upstream.versions.tmp
    mv Upstream.versions.tmp Upstream.versions
    echo "[*] pinned $LIBGIT2_REPO to $VERSION ($REF)" >&2
fi
