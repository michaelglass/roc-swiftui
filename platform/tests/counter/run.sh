#!/usr/bin/env bash
# The generic platform's own test (platform/): builds the counter example against it, generates
# its Swift glue, compiles the harness with the view package's C diff and patch reader,
# and runs it. The counter is no particular app: nothing here names an app's own type. The C
# diff includes the glue's header by name, so clang compiles it first: swiftc hands a .c file
# to its link step without the include path.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
package="$root/packages/view"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$platform/examples/counter/main.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
# readme: clang
clang -c -Wall -Wextra -Werror -I "$work" "$package/host/ViewDiff.c" -o "$work/ViewDiff.o"
# readme: end
clang -c -Wall -Wextra -Werror "$here/../contacts/Harness/Runtime.c" -o "$work/Runtime.o"
# A debug build (-D DEBUG): the typed boxes count what their deinit frees.
swiftc -swift-version 6 -warnings-as-errors -D DEBUG \
    -import-objc-header "$here/../contacts/Harness/Bridging.h" -I "$work" -I "$package/host" \
    "$work/RocGlue.swift" "$package/host/ViewPatch.swift" "$package/host/LazyParts.swift" "$platform/host/ServiceUses.swift" "$here/Harness/main.swift" \
    "$work/ViewDiff.o" "$work/Runtime.o" "$work/app.a" \
    -o "$work/counter-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/counter-test"
