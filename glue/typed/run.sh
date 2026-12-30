#!/usr/bin/env bash
# Builds the fixture platform's archive, generates its Swift glue, compiles the harness
# against both and runs it. Every shape the glue supports has a test here.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
roc="${ROC:-$root/scripts/roc.sh}"
"$roc" build --target=arm64mac --output="$work/app.a" "$here/app.roc" > /dev/null
# readme: glue
"$roc" glue "$here/../SwiftGlue.roc" "$work" "$here/platform.roc" > /dev/null
# readme: end
# Views nest in their value types: the only top-level view classes are the core's own.
if grep -E '^final class [A-Za-z]+View\b' "$work/RocGlue.swift" | grep -vE '^final class Roc(List|Str)View\b'; then
    echo "FAIL a view class is declared at the top level" >&2
    exit 1
fi
# Built as a debug build is (-D DEBUG), so the typed boxes count what their deinit frees.
swiftc -O -swift-version 6 -warnings-as-errors -D DEBUG \
    -import-objc-header "$work/roc_swift_abi.h" \
    "$work/RocGlue.swift" "$here"/Harness/*.swift "$work/app.a" -o "$work/harness" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/harness"
# Only the glue makes a RocOwned or calls a memo input's layout functions on raw values: a
# host that takes a C value it may not own, or releases one, must not compile. Nor may it take
# a lent box's raw pointer, lend a box to a procedure that takes it, or open into cases a union
# with a tag of two payloads or one no `…Owned` variant returns. A typed box goes only to the
# wrappers that take its own type: not to another's, not as the shared `RocOpaqueBox`, and its
# pointer cannot be read to hand it to a C symbol, nor a raw pointer wrapped as one. And a typed
# box is noncopyable: once passed back (or a value holding it), it cannot be passed again, lent,
# or copied first to pass twice.
for door in \
    "take:_ = RocOwned<MemoShapes>(taking: roc_memo_fixture(0)):'RocOwned<Input>' initializer is inaccessible" \
    "release:MemoShapes.rocRelease(roc_memo_fixture(0), RocMemoKey()):'RocMemoKey' initializer is inaccessible" \
    "lend:_ = RocOpaqueBox(taking: nil).lent():'lent' is inaccessible" \
    "paired:_ = MemoPairedResult.Cases.self:type 'MemoPairedResult' has no member 'Cases'" \
    "take:Roc.heldDrop(lending: held):extraneous argument label 'lending:' in call" \
    "step:_ = Roc.heldStep(lending: held, 0):extraneous argument label 'lending:' in call" \
    "unheld:_ = MemoTaken.Cases.self:type 'MemoTaken' has no member 'Cases'" \
    "typed-lend:_ = held.lent():'lent' is inaccessible" \
    "typed-pointer:roc_held_drop(held.pointer):'pointer' is inaccessible" \
    "typed-other:_ = Roc.heldStep(tally, 0):cannot convert value of type 'Kept.Tally' to expected argument type 'Held'" \
    "typed-lent-other:_ = Roc.keptCount(lending: held):cannot convert value of type 'Held' to expected argument type 'Kept.Tally'" \
    "typed-untyped:Roc.heldDrop(RocOpaqueBox(taking: nil)):cannot convert value of type 'RocOpaqueBox' to expected argument type 'Held'" \
    "typed-forge:_ = Held(taking: nil):'Held' initializer is inaccessible" \
    "typed-forge-other:Roc.heldDrop(Held(taking: Roc.labelledSplit(\"x\").held.pointer)):'Held' initializer is inaccessible" \
    "typed-raw:Roc.keptDrop(nil):'nil' is not compatible with expected argument type 'Kept.Tally'"; do
    name="${door%%:*}"
    rest="${door#*:}"
    # `held` and `tally` stand in for boxes the host holds: it cannot make one itself.
    printf 'func door(held: consuming Held, tally: consuming Kept.Tally) { %s }\n' "${rest%:*}" > "$work/door.swift"
    if swiftc -typecheck -swift-version 6 -import-objc-header "$work/roc_swift_abi.h" \
        "$work/RocGlue.swift" "$here"/Harness/*.swift "$work/door.swift" > "$work/door.log" 2>&1; then
        echo "FAIL door $name: compiled" >&2
        exit 1
    fi
    grep -qF "${rest##*:}" "$work/door.log" || { cat "$work/door.log" >&2; exit 1; }
done
echo "ok doors closed"
# A typed box moves: passing it back twice, using it after, and copying it first do not compile.
# Swift checks moves after type checking, so these are compiled to SIL, not just type checked.
for door in \
    "typed-twice:Roc.heldDrop(held); Roc.heldDrop(held):'held' consumed more than once" \
    "typed-copied:let copy = held; Roc.heldDrop(copy); Roc.heldDrop(held):'held' consumed more than once" \
    "typed-lent-after:Roc.heldDrop(held); _ = Roc.heldName(lending: held):'held' used after consume" \
    "typed-stepped-twice:_ = Roc.heldStep(held, 1); _ = Roc.heldStep(held, 2):'held' consumed more than once" \
    "typed-field-twice:let step = Roc.heldStep(held, 1); Roc.heldDrop(step.held); Roc.heldDrop(step.held):'step' consumed more than once" \
    "typed-list-twice:let many = Roc.heldMany(\"x\"); _ = Roc.heldAllOrder(many); _ = Roc.heldAllOrder(many):'many' consumed more than once"; do
    name="${door%%:*}"
    rest="${door#*:}"
    printf 'func door(held: consuming Held, tally: consuming Kept.Tally) { %s }\n' "${rest%:*}" > "$work/door.swift"
    if swiftc -emit-sil -wmo -o /dev/null -swift-version 6 -import-objc-header "$work/roc_swift_abi.h" \
        "$work/RocGlue.swift" "$here"/Harness/*.swift "$work/door.swift" > "$work/door.log" 2>&1; then
        echo "FAIL door $name: compiled" >&2
        exit 1
    fi
    grep -qF "${rest##*:}" "$work/door.log" || { cat "$work/door.log" >&2; exit 1; }
done
echo "ok a typed box moves"
# The accounting fails the run on a double free.
if "$work/harness" double-free > "$work/double-free.log" 2>&1; then
    echo "FAIL double free went unnoticed" >&2
    exit 1
fi
grep -qF "not a live allocation start" "$work/double-free.log" || { cat "$work/double-free.log" >&2; exit 1; }
echo "ok double free"
# A Decimal that Dec can't hold exactly fails the run, naming the value. (The subshell
# keeps the shell's trap report in the log.)
for case in "dec-precision:0.0000000000000000001 has more than 18 fraction digits" \
    "dec-range:1000000000000000000000 is beyond Dec's range"; do
    if ("$work/harness" "${case%%:*}"; exit $?) > "$work/dec.log" 2>&1; then
        echo "FAIL ${case%%:*} went unnoticed" >&2
        exit 1
    fi
    grep -qF "${case#*:}" "$work/dec.log" || { cat "$work/dec.log" >&2; exit 1; }
done
echo "ok dec refusals"
# Refused shapes and naming collisions fail the generation, naming the types.
for refused in \
    "dict:SwiftGlue: Dict is not supported" \
    "set:SwiftGlue: Set is not supported" \
    "try-error:SwiftGlue: the error of the Try take_for_host returns must be a record, tuple or tag union, to conform to Swift's \`Error\`" \
    "collision:SwiftGlue: two types are both named \`FooBar\`: the anonymous record foo__bar_for_host takes and the anonymous record foo_bar_for_host takes" \
    "fields:SwiftGlue: fields \`aB\` and \`a_b\` of \`Take\` are both \`aB\` in Swift" \
    "view-collision:SwiftGlue: \`Foo.View\`, a view the glue declares for the anonymous record foo_for_host! takes, is also the anonymous record in field \`view\` of \`Foo\`" \
    "box-in-tag:SwiftGlue: an opaque box is supported only as a record field (in tag \`Has\`" \
    "one-tag-box:SwiftGlue: an opaque box is supported only as a record field (in tag \`Boxed\`" \
    "hosted-box:SwiftGlue: hosted function HostBox.hold! uses a value that holds an opaque box" \
    "hosted-box-kept:SwiftGlue: hosted function HostKept.hold! takes a box and does not give it back in a record" \
    "hosted-box-lost:SwiftGlue: hosted function HostLost.hold! takes a box and does not give it back in a record" \
    "view-wrapper:SwiftGlue: \`bar_for_host\` and \`bar_view_for_host\` are both \`Roc.barView\` in Swift" \
    "memo-tag:SwiftGlue: tag \`SameMemory\` of \`Take\` is \`sameMemory\` in Swift, which the glue declares" \
    "box-generic:SwiftGlue: two opaque boxes would both be \`Tagged\` in Swift, holding different records" \
    "box-name:SwiftGlue: two types are both named \`Tagged\`: the Roc type \`Tagged\` and the opaque box of \`Tagged\`" \
    "box-no-drop:SwiftGlue: the opaque box of \`Tagged\` has no drop entry"; do
    platform="$here/refused/${refused%%:*}.roc"
    want="${refused#*:}"
    if "$roc" glue "$here/../SwiftGlue.roc" "$work/refused" "$platform" > "$work/refused.log" 2>&1; then
        echo "FAIL refused ${refused%%:*}: glue succeeded" >&2
        exit 1
    fi
    grep -qF "$want" "$work/refused.log" || {
        echo "FAIL refused ${refused%%:*}: want \"$want\"" >&2
        cat "$work/refused.log" >&2
        exit 1
    }
done
echo "ok refused"
