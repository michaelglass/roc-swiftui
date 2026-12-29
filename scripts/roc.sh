#!/usr/bin/env bash
# Runs the Roc compiler pinned in roc/NIGHTLY. Install it with `mise run roc-bump`.
# The install is shared (~/.local/share/roc-nightly), so projects on one nightly share downloads.
# Roc exits 2 when it found warnings, and every warning in this repository fails: it fetches no
# packages, so every warning is ours.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
home=${ROC_NIGHTLY_HOME:-$HOME/.local/share/roc-nightly}
tag=$(tr -d '[:space:]' < "$root/roc/NIGHTLY")
stamp=${tag#nightly-}
roc="$home/dl/roc_nightly-macos_apple_silicon-$stamp/roc"
if [ ! -x "$roc" ]; then
    echo "Roc $tag is not installed: run mise run roc-bump" >&2
    exit 1
fi
# A segfault (exit 139) is usually a known nightly crash, not a fault in the code: a race between
# compiler jobs (likely roc#13662, open in nightly-2026-12-28). It passes with `--jobs=1`, so a
# check, test or build that segfaults runs once more with `--no-cache --jobs=1` (glue takes only
# --no-cache); the second run's answer, a real type error included, is the one given. Some type
# errors crash that run too (roc#14275, open), which the hint below is for.
status=0
"$roc" "$@" || status=$?
if [ "$status" -eq 139 ] && [ "$#" -gt 0 ]; then
    case "$1" in
        check | test | build) again=(--no-cache --jobs=1) ;;
        glue) again=(--no-cache) ;;
        *) again=() ;;
    esac
    if [ "${#again[@]}" -gt 0 ]; then
        echo "roc.sh: Roc crashed (exit 139, a known nightly crash); running it again with ${again[*]}." >&2
        status=0
        "$roc" "$1" "${again[@]}" "${@:2}" || status=$?
    fi
fi
if [ "$status" -eq 139 ]; then
    cat >&2 <<'HINT'
roc.sh: Roc crashed (exit 139, a segfault). This is a known Roc nightly crash: retry. It often
hits the first check of a fresh copy, or a busy machine. It can also come before a real type
error, so if retrying doesn't help, look at the code you just changed.
HINT
fi
exit "$status"
