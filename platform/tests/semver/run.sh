#!/usr/bin/env bash
# scripts/release.sh works out the next version from what changed: each change is made to a copy of this
# repository whose last release is 0.4.2, served from this Mac, and its changelogs own up to no more than a fix.
set -euo pipefail
root="$(cd "$(dirname "$0")/../../.." && pwd)"
work=$(mktemp -d)
server=""
trap '[ -z "$server" ] || { kill "$server"; wait "$server" 2> /dev/null || true; }; rm -rf "$work"' EXIT
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')

mkdir "$work/base" "$work/served"
(cd "$root" && cp -R glue LICENSE LICENSES packages platform roc scripts "$work/base/")
printf '# Changelog\n\n## Unreleased\n' | tee "$work"/base/{glue,packages/ui,packages/view}/CHANGELOG.md > /dev/null
printf '# Changelog\n\n## Unreleased\n\n- fix: a thing.\n' > "$work/base/platform/CHANGELOG.md"
mv "$(RELEASE_URL="http://127.0.0.1:$port/0.4.2" "$work/base/scripts/release.sh" make 0.4.2)" "$work/served/0.4.2"
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$work/served" > "$work/server.log" 2>&1 &
server=$!
for _ in $(seq 50); do curl -fs "http://127.0.0.1:$port/" > /dev/null && break; sleep 0.1; done

# `expect_next name want last file perl`: with that change to the file, the next version is `want`.
expect_next() {
    local name=$1 want=$2 last=$3 file=$4 change=$5 copy got
    copy=$(mktemp -d "$work/copy.XXXXXX")
    cp -R "$work/base/." "$copy"
    if [ -n "$change" ]; then
        perl -0pi -e "$change" "$copy/$file"
        ! cmp -s "$copy/$file" "$work/base/$file" || { echo "FAIL $name: nothing was changed"; return 1; }
    fi
    # The trial is said to be at the same host as the last release: to Roc, another host is another package.
    got=$(LATEST_URL="http://127.0.0.1:$port/$last" RELEASE_URL="http://127.0.0.1:$port/0.4.3" "$copy/scripts/release.sh" prepare 2> "$copy/said") || got="none"
    if [ "$got" = "$want" ] && 
        if [ "$want" = none ]; then grep -q "say of no change" "$copy/said"; else grep -qx "## $want" "$copy/glue/CHANGELOG.md"; fi; then
        echo "ok $name: $want"
    else
        echo "FAIL $name: $got, not $want"
        cat "$copy/said"
        return 1
    fi
}

log=platform/CHANGELOG.md
jobs=()
expect_next "the first release" 0.1.0 none "$log" "" & jobs+=($!)
expect_next "a fix" 0.4.3 0.4.2 "$log" "" & jobs+=($!)
expect_next "a fix in view, which ui and platform use" 0.4.3 0.4.2 packages/view/roc/View.roc 's/\A/## Said better.\n/' & jobs+=($!)
expect_next "nothing in the changelogs" none 0.4.2 "$log" 's/^- fix.*\n//m' & jobs+=($!)
for job in "${jobs[@]}"; do wait "$job" || failed=1; done
jobs=()
expect_next "a module taken away" 0.5.0 0.4.2 packages/ui/roc/main.roc 's/, UiTest\]/]/' & jobs+=($!)
expect_next "more asked of an app's program" 0.5.0 0.4.2 platform/main.roc 's/(subscriptions : model -> List\(Subscription\(msg\)\),)/$1\n\t\t\ttitle : Str,/' & jobs+=($!)
expect_next "a break only the changelog tells of" 0.5.0 0.4.2 "$log" 's/- fix:/- fix!:/' & jobs+=($!)
for job in "${jobs[@]}"; do wait "$job" || failed=1; done
exit "${failed:-0}"
