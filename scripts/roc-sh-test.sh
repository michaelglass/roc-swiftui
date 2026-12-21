#!/usr/bin/env bash
# Tests scripts/roc.sh: every warning fails (with the pinned compiler, a copy of the counter
# example with an unused variable in it exits 2), and a segfault prints a hint and keeps its exit
# code, 139.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The real compiler, on a copy of platform/ (whose counter example names its platform by a
# relative path) beside a link to packages/, whose package the example names.
probe="$root/build/roc-sh-test"
rm -rf "$probe"
mkdir -p "$probe"
cp -R "$root/platform" "$probe/platform"
ln -s "$root/packages" "$probe/packages"
app="$probe/platform/examples/counter/main.roc"
before='init = || ({ count: 0, note: "" }, [])'
grep -qxF "$before" "$app"
sed -i '' 's/^init = || ({ count: 0, note: "" }, \[\])$/init = || {\
	unused = 1\
	({ count: 0, note: "" }, [])\
}/' "$app"
got=0
"$root/scripts/roc.sh" check "$app" > "$work/stdout" 2> "$work/stderr" || got=$?
rm -rf "$probe"
if [ "$got" -eq 2 ] && grep -q '^── ● unused variable ' "$work/stderr"; then
    echo "ok   the pinned compiler: an unused variable in the counter exits 2"
else
    echo "FAIL the pinned compiler: an unused variable in the counter exited $got"
    grep '^── ' "$work/stderr" | sed 's/^/    /'
    echo "roc-sh-test: 1 failed" >&2
    exit 1
fi

# A compiler that segfaults: a stand-in at the pinned path, under a nightly home of its own. It
# logs each run's arguments. One that always segfaults is run again with --no-cache --jobs=1 and
# then exits 139 with the hint; one that segfaults only on its first run passes on the second.
tag=$(tr -d '[:space:]' < "$root/roc/NIGHTLY")
fake="$work/home/dl/roc_nightly-macos_apple_silicon-${tag#nightly-}"
mkdir -p "$fake"
fake_roc() {
    printf '#!/usr/bin/env bash\necho "$*" >> %q\n%s\n' "$work/runs" "$1" > "$fake/roc"
    chmod +x "$fake/roc"
    rm -f "$work/runs"
}
fail_segfault() {
    echo "FAIL a segfault ($1): exited $got, ran:"
    sed 's/^/    /' "$work/runs" "$work/stderr"
    echo "roc-sh-test: 1 failed" >&2
    exit 1
}
fake_roc 'kill -SEGV $$'
got=0
ROC_NIGHTLY_HOME="$work/home" "$root/scripts/roc.sh" check main.roc > "$work/stdout" 2> "$work/stderr" || got=$?
if [ "$got" -eq 139 ] && [ "$(sed -n 2p "$work/runs")" = "check --no-cache --jobs=1 main.roc" ] \
    && grep -q 'known Roc nightly crash: retry' "$work/stderr" \
    && grep -q 'look at the code you just changed' "$work/stderr"; then
    echo "ok   a segfault every run: run again with --no-cache --jobs=1, then exits 139 with the hint"
else
    fail_segfault "every run"
fi
fake_roc "if [ -e $(printf %q "$work/once") ]; then exit 0; fi; touch $(printf %q "$work/once"); kill -SEGV \$\$"
got=0
ROC_NIGHTLY_HOME="$work/home" "$root/scripts/roc.sh" test main.roc > "$work/stdout" 2> "$work/stderr" || got=$?
if [ "$got" -eq 0 ] && [ "$(wc -l < "$work/runs" | tr -d ' ')" -eq 2 ] \
    && ! grep -q 'known Roc nightly crash: retry' "$work/stderr"; then
    echo "ok   a segfault on the first run only: the second run, with --no-cache --jobs=1, passes"
else
    fail_segfault "first run only"
fi
fake_roc 'kill -SEGV $$'
got=0
ROC_NIGHTLY_HOME="$work/home" "$root/scripts/roc.sh" fmt --check platform > "$work/stdout" 2> "$work/stderr" || got=$?
if [ "$got" -eq 139 ] && [ "$(wc -l < "$work/runs" | tr -d ' ')" -eq 1 ]; then
    echo "ok   a segfault in fmt: not run again (it takes neither flag), exits 139"
else
    fail_segfault "fmt"
fi
