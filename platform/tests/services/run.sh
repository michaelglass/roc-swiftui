#!/usr/bin/env bash
# scripts/services.sh: the services each example uses, and no others, read from its archive, in a dev
# build and an optimised one; a second run leaves nothing of the first; and a call to a service the script
# does not know is refused, by name.
set -euo pipefail
platform="$(cd "$(dirname "$0")/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# `uses opt example service…`: fails unless the example's archive has exactly these.
uses() {
    local opt=$1 example=$2 at="$work/$1-$2" found
    shift 2
    mkdir "$at"
    "$roc" build --opt="$opt" --target=arm64mac --output="$at/app.a" "$platform/examples/$example/main.roc" > /dev/null
    "$root/scripts/services.sh" "$at/app.a" "$at/services"
    found=$(cd "$at/services" && for file in Live*.swift; do echo "$file"; done | sed -e 's/^Live//' -e 's/\.swift$//' | grep -vx Services | sort | tr '\n' ' ' || true)
    if [ "$found" != "$(printf '%s\n' "$@" | sed '/^$/d' | sort | tr '\n' ' ')" ]; then
        echo "FAIL $example ($opt) has: ${found:-none}"
        return 1
    fi
    echo "ok $example ($opt) has ${found:-none}"
}

jobs=()
for opt in dev speed; do
    uses $opt counter & jobs+=($!)
    uses $opt contacts AddressBook FileImport Settings & jobs+=($!)
    uses $opt reminders Notifications & jobs+=($!)
    uses $opt search Http & jobs+=($!)
    uses $opt own & jobs+=($!)
done
failed=0
for job in "${jobs[@]}"; do wait "$job" || failed=1; done
[ "$failed" -eq 0 ]

"$root/scripts/services.sh" "$work/dev-counter/app.a" "$work/dev-contacts/services"
[ "$(ls "$work/dev-contacts/services")" = LiveServices.swift ]
echo "ok a second run leaves nothing of the first"

echo 'void roc_uses_moon_phase(void); void f(void) { roc_uses_moon_phase(); }' > "$work/moon.c"
clang -c "$work/moon.c" -o "$work/moon.o"
ar rcs "$work/moon.a" "$work/moon.o"
if "$root/scripts/services.sh" "$work/moon.a" "$work/moon" 2> "$work/moon.log"; then
    echo "FAIL a service it does not know was taken"
    exit 1
fi
grep -q "uses MoonPhase, which has no .*/LiveMoonPhase.swift" "$work/moon.log"
echo "ok a service it does not know is refused, by name"
