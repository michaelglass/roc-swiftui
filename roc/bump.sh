#!/usr/bin/env bash
# Installs the Roc nightly named in roc/NIGHTLY (its compiler and its source, which holds the
# glue specs) under $ROC_NIGHTLY_HOME (default ~/.local/share/roc-nightly).
# `--latest` installs the newest nightly instead and moves the pin to it.
set -euo pipefail
cd "$(dirname "$0")/.."
home=${ROC_NIGHTLY_HOME:-$HOME/.local/share/roc-nightly}
if [ "${1:-}" = "--latest" ]; then
    # Not a `-safe` release: it is the same compiler built slower, and has no source archive.
    tag=$(gh release list -R roc-lang/nightlies --limit 20 --json tagName \
        -q '[.[].tagName | select(endswith("-safe") | not)][0]')
else
    tag=$(tr -d '[:space:]' < roc/NIGHTLY)
fi
stamp=${tag#nightly-}

# Downloads `asset` of release `tag` into `dir` and unpacks it, unless already there.
fetch() {
    local tag=$1 asset=$2 dir=$3
    local name=${asset%.tar.gz}
    mkdir -p "$dir"
    if [ ! -d "$dir/$name" ]; then
        gh release download -R roc-lang/nightlies "$tag" -p "$asset" -D "$dir" --clobber
        tar -xzf "$dir/$asset" -C "$dir"
    fi
    echo "$dir/$name"
}

compiler=$(fetch "$tag" "roc_nightly-macos_apple_silicon-$stamp.tar.gz" "$home/dl")
source=$(fetch "$tag" "roc_nightly-source-$stamp.tar.gz" "$home/src-dl")
[ -x "$compiler/roc" ] || { echo "roc-bump: no roc in $compiler" >&2; exit 1; }
[ -d "$source/src/glue/src" ] || { echo "roc-bump: no glue specs in $source" >&2; exit 1; }
printf '%s\n' "$tag" > roc/NIGHTLY
"$compiler/roc" version
