import Foundation

// readme: hosted
/// The fixture platform's hosted functions.
enum RocHosted: RocHostedFunctions {
    static func hostGreet(_ arg0: String) -> String { "hello " + arg0 }
    // Unchecked: the harness and the Roc it calls run on one thread.
    nonisolated(unsafe) static var kept: [(Kinded, UInt64)] = []
    static func hostKeep(_ arg0: Kinded, _ arg1: UInt64) { kept.append((arg0, arg1)) }
    static func hostReversed(_ arg0: [UInt8]) -> [UInt8] { arg0.reversed() }
    static func hostMatched(_ arg0: RocBox, _ arg1: RocBox) -> Roc_HostedMatchedResult {
        Roc_HostedMatchedResult(one: arg0, other: arg1, alike: arg0 == arg1)
    }
}
// readme: end

func expectEqual<T: Equatable>(_ got: T, _ want: T, _ label: String) {
    guard got == want else {
        print("FAIL \(label): got \(got), want \(want)")
        exit(1)
    }
}

func failed(_ label: String) -> Never {
    print("FAIL \(label)")
    exit(1)
}

/// Compiles only for a `Sendable` type.
func requireSendable<T: Sendable>(_: T.Type) {}

// A byte list is an array both ways, like any list: the wrapper builds Roc's list from the
// argument and copies the result out, releasing it.
let bytes: [UInt8] = Roc.bytes([1, 2, 3])
expectEqual(bytes, [1, 2, 3, 42], "bytes")
let manyBytes = [UInt8](repeating: 7, count: 100)
expectEqual(Roc.bytes(manyBytes), manyBytes + [42], "bytes, allocated")
expectEqual(Roc.bytes([]), [42], "bytes from none")
Accounting.check("bytes")
// The guarded variant still works on Roc's own list.
guard
    let guardedBytes = withUnsafeTemporaryAllocation(
        of: jmp_buf.self, capacity: 1,
        { jump in
            Roc.bytesGuarded(jump.baseAddress!, RocList.ownedBytes([9]))
        })
else { failed("bytes guarded") }
expectEqual(guardedBytes.bytes, [9, 42], "bytes guarded")
guardedBytes.releaseBytes()
Accounting.check("bytes guarded")

// Scalars, records and tuples: Swift imports the header's structs with Roc's layout.
expectEqual(MemoryLayout<RocDec>.alignment, 16, "RocDec alignment")
expectEqual(MemoryLayout<Roc_Scalars>.size, 48, "scalars record size")
expectEqual(MemoryLayout<Roc_Scalars>.alignment, 16, "scalars record alignment")
expectEqual(MemoryLayout<Roc_Scalars>.offset(of: \.i8), 47, "scalars record i8 offset")
expectEqual(MemoryLayout<Roc_PairResult>.offset(of: \._0), 8, "pair result Str offset")
// C and Swift keywords as field names: the C member gets a trailing underscore.
expectEqual(MemoryLayout<Roc_Nested_Entry>.offset(of: \.default_), 0, "nested entry default offset")
expectEqual(MemoryLayout<Roc_Nested_Entry>.offset(of: \.int_), 8, "nested entry int offset")
// Declared order with padding: `_pad0` holds the `_ : U16` bytes, C adds the trailing
// padding, and the zero-sized `z` has no member.
expectEqual(MemoryLayout<Roc_Padded>.size, 48, "padded size")
expectEqual(MemoryLayout<Roc_Padded>.alignment, 16, "padded alignment")
expectEqual(MemoryLayout<Roc_Padded>.offset(of: \._pad0), 1, "padded _pad0 offset")
expectEqual(MemoryLayout<Roc_Padded>.offset(of: \.d), 16, "padded d offset")
expectEqual(MemoryLayout<Roc_Padded>.offset(of: \.b), 32, "padded b offset")
print("ok layouts")

// Str: small strings (up to 23 bytes) live in the struct itself; 24 bytes and up are
// allocated. The empty string is the small string of length 0.
let small23 = String(repeating: "s", count: 23)
let big24 = String(repeating: "b", count: 24)
func isSmall(_ s: RocStr) -> Bool { s.length < 0 }
let empty = RocCore.makeStr("")
expectEqual(
    empty.bytes == nil && empty.capacity_or_alloc_ptr == 0 && empty.length == Int.min, true, "empty Str encoding")
expectEqual(isSmall(RocCore.makeStr(small23)), true, "23-byte Str is small")
expectEqual(Accounting.live, 0, "a small Str allocates nothing")
let big = RocCore.makeStr(big24)
expectEqual(isSmall(big), false, "24-byte Str is big")
expectEqual(big.length, 24, "24-byte Str length")
expectEqual(big.capacity_or_alloc_ptr, 24 << 1, "24-byte Str capacity")
expectEqual(Accounting.live, 1, "a big Str is one allocation")
expectEqual(RocCore.readStr(big), big24, "read a big Str")
RocCore.releaseStr(big)
Accounting.check("str encoding")

for s in ["", "short", small23, big24, "a string longer than twenty-three bytes", "ünïcödé ✓"] {
    let out = roc_text(RocCore.makeStr(s))
    expectEqual(RocCore.readStr(out), s + "!", "text \(s)")
    RocCore.releaseStr(out)
}
Accounting.check("text")

// A refcount of 0 marks static data: releasing it changes nothing and frees nothing (the
// accounting fails the run if anything is freed at an address Roc did not allocate).
let staticBlock = UnsafeMutableRawPointer.allocate(byteCount: 8 + 30, alignment: 8)
staticBlock.storeBytes(of: 0, as: Int.self)
let literal = Array("a static string of thirty bytes".utf8.prefix(30))
literal.withUnsafeBytes { (staticBlock + 8).copyMemory(from: $0.baseAddress!, byteCount: 30) }
let staticStr = RocStr(
    bytes: (staticBlock + 8).assumingMemoryBound(to: UInt8.self), capacity_or_alloc_ptr: 30 << 1, length: 30)
RocCore.releaseStr(staticStr)
expectEqual(staticBlock.load(as: Int.self), 0, "static refcount untouched by a release")
RocCore.retain(staticBlock + 8)
expectEqual(staticBlock.load(as: Int.self), 0, "static refcount untouched by a retain")
staticBlock.deallocate()
Accounting.check("static")

// A big Str whose capacity word is 0 owns nothing: Roc's release (`RocStr.decref` in
// src/builtins/str.zig) hands the capacity word to `utils.decref`, which returns early when
// it is 0, so the glue's release must too. The word before its
// bytes reads as a unique refcount, so a release that went ahead would free an address Roc
// never allocated, and the accounting would fail the run.
let unownedBlock = UnsafeMutableRawPointer.allocate(byteCount: 8 + 30, alignment: 8)
unownedBlock.storeBytes(of: 1, as: Int.self)
literal.withUnsafeBytes { (unownedBlock + 8).copyMemory(from: $0.baseAddress!, byteCount: 30) }
let unownedStr = RocStr(
    bytes: (unownedBlock + 8).assumingMemoryBound(to: UInt8.self), capacity_or_alloc_ptr: 0, length: 30)
expectEqual(RocCore.readStr(unownedStr), String(decoding: literal, as: UTF8.self), "read a capacity-0 Str")
RocCore.releaseStr(unownedStr)
expectEqual(unownedBlock.load(as: Int.self), 1, "capacity-0 Str refcount untouched by a release")
unownedBlock.deallocate()
Accounting.check("capacity-0 str")

// List(Str): refcounted elements, so a two-word header; releasing the list releases them.
let strSize = MemoryLayout<RocStr>.size
let strAlignment = MemoryLayout<RocStr>.alignment
let strElements = RocElements.refcounted { RocCore.releaseStr($0.load(as: RocStr.self)) }
func makeStrs(_ items: [String]) -> RocList {
    RocCore.makeList(count: items.count, elements: strElements, elementSize: strSize, elementAlignment: strAlignment) {
        $0.storeBytes(of: RocCore.makeStr(items[$1]), as: RocStr.self)
    }
}
func readStrs(_ l: RocList) -> [String] {
    var out: [String] = []
    RocCore.readList(l, elementSize: strSize) { at, _ in out.append(RocCore.readStr(at.load(as: RocStr.self))) }
    return out
}
func releaseStrs(_ l: RocList) {
    RocCore.releaseList(l, elements: strElements, elementSize: strSize, elementAlignment: strAlignment)
}
for items in [[], ["a", String(repeating: "b", count: 40)]] {
    let out = roc_words(makeStrs(items))
    expectEqual(readStrs(out), items + ["added"], "words \(items)")
    releaseStrs(out)
}
Accounting.check("words")

// List(U64): plain elements, a one-word header.
func makeU64s(_ items: [UInt64]) -> RocList {
    RocCore.makeList(count: items.count, elements: .plain, elementSize: 8, elementAlignment: 8) {
        $0.storeBytes(of: items[$1], as: UInt64.self)
    }
}
func readU64s(_ l: RocList) -> [UInt64] {
    var out: [UInt64] = []
    RocCore.readList(l, elementSize: 8) { at, _ in out.append(at.load(as: UInt64.self)) }
    return out
}
for items in [[], [0, 1, UInt64.max / 2]] {
    let out = roc_numbers(makeU64s(items))
    expectEqual(readU64s(out), items.map { $0 * 2 }, "numbers \(items)")
    RocCore.releaseList(out, elements: .plain, elementSize: 8, elementAlignment: 8)
}
Accounting.check("numbers")

// Seamless slices: the result points into the argument's allocation, which the slice's
// capacity word holds (low bit set); releasing it frees the whole allocation.
let tail = roc_tail(makeU64s([1, 2, 3]))
expectEqual(tail.isSeamlessSlice, true, "tail is a seamless slice")
expectEqual(readU64s(tail), [2, 3], "tail")
RocCore.releaseList(tail, elements: .plain, elementSize: 8, elementAlignment: 8)
Accounting.check("tail")

// A slice of refcounted elements releases every element of its allocation, the dropped
// ones included (their count is the word before the refcount).
// The last element is big, so counting by the slice's `length` would leak it.
let tailWords = roc_tail_words(makeStrs([big24, "x", "third string, also over 23 bytes"]))
expectEqual(tailWords.isSeamlessSlice, true, "tail_words is a seamless slice")
expectEqual(readStrs(tailWords), ["x", "third string, also over 23 bytes"], "tail_words")
releaseStrs(tailWords)
Accounting.check("tail words")

// A retained list needs one release per reference; only the last frees it (and its elements).
let shared = makeStrs([big24])
RocCore.retain(shared.elements!)
releaseStrs(shared)
expectEqual(Accounting.live, 2, "a shared list survives one release")
releaseStrs(shared)
Accounting.check("retain")

// A seamless slice of a big Str: its capacity word holds the allocation's data pointer
// (low bit set), and releasing it frees that allocation, at its start.
let padded40 = "  " + String(repeating: "t", count: 36) + "  "
let trimmed = roc_trimmed(RocCore.makeStr(padded40))
expectEqual(trimmed.capacity_or_alloc_ptr & 1, 1, "trimmed is a seamless slice")
expectEqual(RocCore.readStr(trimmed), String(repeating: "t", count: 36), "trimmed")
RocCore.releaseStr(trimmed)
Accounting.check("str slice")

// The value layer: plain Swift values in and out; the wrapper owns every Roc value it makes.
// Properties are in field-name order; tuples are structs with `f0`, `f1`, ….
let s = Roc.scalars(
    Scalars(b: true, d: Decimal(string: "2.25")!, f: 0.5, i32: -9, i64: -41, i8: -3, u16: 7, u64: 41))
expectEqual(
    s, Scalars(b: false, d: Decimal(string: "3.75")!, f: 2.0, i32: -8, i64: -40, i8: -2, u16: 8, u64: 42),
    "scalars")
Accounting.check("scalars")

// Each number type's extremes round-trip exactly: a Dec with all 18 fraction digits, a Dec
// of large magnitude (35 significant digits, as many as Swift's Decimal keeps exactly
// here), the smallest Dec step, UInt64.max and Int64.min.
let extremes = Extremes(
    d: Decimal(string: "0.123456789012345678")!,
    ds: [
        Decimal(string: "-98765432109876543.210987654321098765")!,
        Decimal(string: "98765432109876543.210987654321098765")!,
        Decimal(string: "-0.000000000000000001")!,
        Decimal(string: "0")!,
    ],
    i64: Int64.min,
    u64: UInt64.max)
expectEqual(Roc.extremes(extremes), extremes, "number extremes")
expectEqual(
    Roc.extremes(Extremes(d: -extremes.d, ds: [], i64: Int64.max, u64: 0)),
    Extremes(d: -extremes.d, ds: [], i64: Int64.max, u64: 0), "number extremes, other ends")
Accounting.check("number extremes")
expectEqual(Roc.pair(Pair(f0: 9, f1: "nine")), PairResult(f0: "nine", f1: 9), "pair")
expectEqual(
    Roc.padded(Padded(a: 1, b: 2, d: Decimal(string: "-7.5")!)), Padded(a: 1, b: 2, d: Decimal(string: "-7.5")!),
    "padded")
expectEqual(Roc.text("hi"), "hi!", "text value")
expectEqual(Roc.unitIn(), "nothing in", "unit argument")
expectEqual(Roc.words(["a"]), ["a", "added"], "words value")
expectEqual(Roc.numbers([1, 2]), [2, 4], "numbers value")
expectEqual(Roc.tailWords([big24, "y", big24 + "z"]), ["y", big24 + "z"], "tail words value")
expectEqual(Roc.trimmed(padded40), String(repeating: "t", count: 36), "trimmed value")
Accounting.check("values")

// Nested anonymous records are named after their field; keyword fields keep their Swift
// names (backticked); List(Dec) has 16-byte aligned elements.
let long = String(repeating: "i", count: 30)
let nested = Roc.nested(
    Nested(
        decs: [Decimal(string: "1.5")!, Decimal(string: "-0.000000000000000001")!],
        entry: Nested.Entry(default: 1, int: long),
        items: [Nested.Items(f0: "a string of more than 23 bytes", f1: Decimal(string: "-2")!)],
        self: true))
expectEqual(
    nested,
    Nested(
        decs: [Decimal(string: "3")!, Decimal(string: "-0.000000000000000002")!],
        entry: Nested.Entry(default: 2, int: long + "?"),
        items: [Nested.Items(f0: "a string of more than 23 bytes", f1: Decimal(string: "-2")!)],
        self: false),
    "nested")
expectEqual(nested.entry.`default`, 2, "nested keyword field")
Accounting.check("nested")

// Tag unions: cases in tag-name order (Roc numbers discriminants that way), the
// discriminant after the payload, a one-payload tag's payload at 0.
expectEqual(MemoryLayout<Roc_Shape>.size, 56, "shape size")
expectEqual(MemoryLayout<Roc_Shape>.offset(of: \.discriminant), 48, "shape discriminant offset")
expectEqual(Shape.plain.makeRoc().discriminant, 2, "Plain is discriminant 2 (Labeled, One, Plain, Two)")
expectEqual(MemoryLayout<Roc_Color>.size, 1, "a union without payloads is one byte")
expectEqual(Color.red.makeRoc(), 2, "Red is discriminant 2 (Blue, Green, Red)")
expectEqual(MemoryLayout<Roc_Tree>.size, 32, "tree size")
expectEqual(MemoryLayout<Roc_AttemptResult>.offset(of: \.discriminant), 24, "attempt discriminant offset")
// A union of one tag has no discriminant: it is just its payload (Str and U64). Payload
// offsets are asserted in the header (Swift reads C union members as computed properties).
expectEqual(MemoryLayout<Roc_Only>.size, 32, "one-tag union size")
print("ok tag layouts")

for v: Shape in [.plain, .one("x"), .two(7, String(repeating: "y", count: 30)), .labeled(a: "a", b: ["b", "c"])] {
    expectEqual(Roc.shape(v), v, "shape \(v)")
}
// A tag whose payload is one anonymous record is a case labelled with its fields (in
// field-name order), not a case holding a struct.
let labeledA = String(repeating: "a", count: 30)
guard case .labeled(a: let gotA, b: let gotB) = Roc.shape(.labeled(a: labeledA, b: [labeledA, "b"])) else {
    failed("labeled: not labeled")
}
expectEqual(gotA, labeledA, "labeled payload Str")
expectEqual(gotB, [labeledA, "b"], "labeled payload list")
// A union whose payloads' largest size (56) is not a multiple of their alignment (16, for
// Dec): Roc puts the discriminant straight after it, where C would pad the payload union.
expectEqual(MemoryLayout<Roc_Mixed>.size, 64, "mixed size")
expectEqual(Mixed.words("a", "b", 1).makeRoc().discriminant, 1, "Words is discriminant 1")
let wordsLong = String(repeating: "w", count: 30)
expectEqual(Roc.mixed(.words(wordsLong, "b", 1)), .words("b", wordsLong, 2), "mixed words")
expectEqual(Roc.mixed(.money(Decimal(string: "1.25")!)), .money(Decimal(string: "2.5")!), "mixed money")
guard case .words(let viewedFirst, _, 2) = Roc.mixedView(.words(wordsLong, "b", 1)).value else { failed("mixed view") }
expectEqual(String(viewedFirst), "b", "mixed view payload")
// An empty record as a tag's payload is a case without one.
expectEqual(Roc.marked(.empty), .full("was empty"), "empty record payload")
expectEqual(Roc.marked(.full("x")), .empty, "to an empty record payload")
// One record shape as a field (a struct) and as a tag's payload (the case's labels).
let sharedX = String(repeating: "x", count: 30)
expectEqual(
    Roc.shared(Shared(field: Shared.Field(x: sharedX, y: 1), tag: .has(x: "in tag", y: 2))),
    Shared(field: Shared.Field(x: "in tag", y: 2), tag: .has(x: sharedX, y: 1)),
    "one record shape as a field and as a tag's labels")
expectEqual(Roc.color(.green), .green, "color")
let t: Tree = .node(.leaf("l"), .node(.leaf("m"), .leaf("r")))
expectEqual(Roc.tree(t), .node(.node(.leaf("r"), .leaf("m")), .leaf("l")), "tree")
// readme: attempt
expectEqual(Roc.attempt(3), .success("3"), "attempt ok")
expectEqual(Roc.attempt(0), .failure(.zero), "attempt zero")
expectEqual(Roc.attempt(12), .failure(.tooBig(12)), "attempt big")
// readme: end
expectEqual(
    Roc.only(.only(String(repeating: "o", count: 30), 1)), .only(String(repeating: "o", count: 30) + "!", 2), "only")
// A union of one tag whose payload is a list (roc-lang/roc#13569): the enum's case holds
// the list, and the C type is the list itself.
expectEqual(Roc.answer([3, 1]), .frames([Frame(window: 3), Frame(window: 1)]), "one tag, list payload")
expectEqual(Roc.answer([]), .frames([]), "one tag, empty list payload")
expectEqual(MemoryLayout<Roc_Answer>.size, MemoryLayout<RocList>.size, "one tag, list payload size")
Accounting.check("tags")

// A list of recursive unions with heap payloads: `forest` returns a seamless slice, so
// releasing it releases every tree of the allocation (the dropped one too), each box
// through RocCore.
let leafText = String(repeating: "leaf ", count: 8)
let forest: [Tree] = [
    .node(.leaf(leafText), .leaf("x")), .leaf(leafText + "2"), .node(.leaf("a"), .node(.leaf(leafText), .leaf("b"))),
]
expectEqual(Roc.forest(forest), Array(forest.dropFirst()), "forest")
Accounting.check("forest")

// A tag union in a record field, and a `Try` of a record with a tag-union error.
let kindName = String(repeating: "k", count: 30)
expectEqual(
    Roc.kinded(Kinded(kind: .plain, name: kindName)), Kinded(kind: .labeled(kindName), name: kindName + "!"),
    "kinded plain")
expectEqual(
    Roc.kinded(Kinded(kind: .labeled(kindName), name: "n")), Kinded(kind: .plain, name: kindName), "kinded labeled")
// readme: lookup
expectEqual(Roc.lookup(4), .success(LookupResultOk(a: "4", b: 8)), "lookup ok")
expectEqual(Roc.lookup(0), .failure(.missing), "lookup missing")
expectEqual(Roc.lookup(12), .failure(.bad("12")), "lookup bad")
// readme: end
Accounting.check("record shapes")

// A shared subtree: both children of `dup`'s result are one box with a refcount of two,
// so releasing the result releases the subtree only when the second reference goes.
let sub: Tree = .node(.leaf(leafText), .leaf("s"))
expectEqual(Roc.dup(sub), .node(sub, sub), "dup")
Accounting.check("shared subtree")

// Hosted functions: Roc calls the host's `RocHosted`, with Swift values both ways.
expectEqual(Roc.callGreet("ann"), "hello ann?", "hosted")
Accounting.check("hosted")
// A big Str (an allocation) through the hosted call, and one Roc still uses after it.
let bigName = String(repeating: "n", count: 30)
expectEqual(Roc.callGreet(bigName), "hello \(bigName)?", "hosted big")
expectEqual(Roc.greetKeep(bigName), "hello \(bigName)\(bigName)", "hosted kept")
Accounting.check("hosted ownership")
// A byte list both ways: the export copies Roc's argument into an array and releases it, and
// makes a new Roc list of the array the host returns.
expectEqual(Roc.callBytes([1, 2, 3]), [3, 2, 1, 0], "hosted bytes")
expectEqual(Roc.callBytes(manyBytes + [8]), [8] + manyBytes + [0], "hosted bytes, allocated")
Accounting.check("hosted bytes")
// Boxes both ways, as they are: each is Roc's again once the host hands it back.
expectEqual(Roc.callMatched(bigName), "one \(bigName) two \(bigName) \(bigName)", "hosted boxes")
Accounting.check("hosted boxes")
// A record and a scalar in, `{}` out.
Roc.stash(Kinded(kind: .labeled(bigName), name: bigName + "!"), 21)
expectEqual(RocHosted.kept.map { $0.0 }, [Kinded(kind: .labeled(bigName), name: bigName + "!")], "hosted record")
expectEqual(RocHosted.kept.map { $0.1 }, [42], "hosted scalar")
Accounting.check("hosted record")

// Views: Roc's values read in place. Each view holds one Roc reference to the allocation
// it reads, taken in `init` and dropped in `deinit`, so a view handed out by another (an
// element, a field, a payload) outlives it. A nested `do` scope ends the outer view's
// lifetime (Swift may end it at its last use anyway; the element must survive either way).
requireSendable(RocStrView.self)
requireSendable(RocListView<RocStrView>.self)
requireSendable(Shape.View.self)
// Views nest in their value types (a Try's in a namespace of its name), so none takes a
// top-level name the app or a framework might use.
requireSendable(Tree.View.self)
requireSendable(AttemptResult.View.self)
requireSendable(AttemptResult.View.Viewed.self)
requireSendable(Shape.Viewed.self)
do {
    let kept: RocStrView
    let keptBig: RocStrView
    do {
        let v = Roc.wordsView(["a", String(repeating: "z", count: 40)])
        expectEqual(v.count, 3, "view count")
        expectEqual(String(v[1]), String(repeating: "z", count: 40), "view element")
        expectEqual(Array(v[1].utf8.prefix(2)), [122, 122], "view utf8")
        expectEqual(v.map { String($0) }, ["a", String(repeating: "z", count: 40), "added"], "view elements")
        kept = v[2]
        keptBig = v[1]
    }
    expectEqual(String(kept), "added", "element outlives list view")
    // The list's allocation is gone; the big element's allocation is kept by its view alone.
    expectEqual(Accounting.live, 1, "a big element keeps only its own allocation")
    expectEqual(String(keptBig), String(repeating: "z", count: 40), "big element outlives list view")
}
// Seamless slices: a view holds the allocation the slice points into.
expectEqual(String(Roc.trimmedView(padded40)), String(repeating: "t", count: 36), "Str slice view")
do {
    let last: RocStrView
    do { last = Roc.tailWordsView([big24, "y", big24 + "z"])[1] }
    expectEqual(String(last), big24 + "z", "list slice element outlives its view")
}
Accounting.check("views")

// A record view reads its fields in place; a record field shares its allocation, and a
// record element of a list holds the list's allocation on its own.
do {
    let item: Nested.Items.View
    let entry: Nested.Entry.View
    do {
        let n = Roc.nestedView(
            Nested(
                decs: [Decimal(string: "1.5")!], entry: Nested.Entry(default: 1, int: long),
                items: [Nested.Items(f0: "a string of more than 23 bytes", f1: Decimal(string: "-2")!)], self: true))
        expectEqual(n.decs.map { $0 }, [Decimal(string: "3")!], "record view list of Dec")
        expectEqual(n.`self`, false, "record view scalar")
        entry = n.entry
        item = n.items[0]
    }
    expectEqual(entry.`default`, 2, "record field view outlives its record view")
    expectEqual(String(entry.int), long + "?", "record field view Str")
    expectEqual(String(item.f0), "a string of more than 23 bytes", "record element outlives its list view")
    expectEqual(item.f1, Decimal(string: "-2")!, "record element Dec")
}
Accounting.check("record views")

// A tag-union view reads the tag in place; heap payloads are views.
do {
    let a: RocStrView
    let b: RocListView<RocStrView>
    let longA = String(repeating: "a", count: 30)
    let longC = String(repeating: "c", count: 30)
    do {
        let s = Roc.shapeView(.labeled(a: longA, b: ["b", longC]))
        guard case .labeled(a: let viewedA, b: let viewedB) = s.value else { failed("shape view: not labeled") }
        a = viewedA
        b = viewedB
    }
    expectEqual(String(a), longA, "union view payload Str")
    expectEqual(b.map { String($0) }, ["b", longC], "union view payload list")
    guard case .two(let n, let y) = Roc.shapeView(.two(7, longA)).value else { failed("shape view: not two") }
    expectEqual(n, 7, "union view scalar payload")
    expectEqual(String(y), longA, "union view second payload")
    guard case .plain = Roc.shapeView(.plain).value else { failed("shape view: not plain") }
    guard case .green = Roc.colorView(.green).value else { failed("color view") }
    guard case .only(let o, 2) = Roc.onlyView(.only("o", 1)).value else { failed("one-tag view") }
    expectEqual(String(o), "o!", "one-tag view payload")
    guard case .success(let three) = Roc.attemptView(3).value, case .failure(let big) = Roc.attemptView(12).value,
        case .tooBig(12) = big.value
    else { failed("Try view") }
    expectEqual(String(three), "3", "Try view success")
    guard case .success(let found) = Roc.lookupView(4).value else { failed("Try of a record view") }
    expectEqual([String(found.a)], ["4"], "Try of a record view field")
}
Accounting.check("union views")

// A recursive union: a payload's subtree is a view holding its box, so it outlives the
// tree; a list of them (a seamless slice) holds the whole allocation.
do {
    let left: Tree.View
    do {
        let tv = Roc.treeView(.node(.leaf(leafText), .node(.leaf("m"), .leaf("r"))))
        guard case .node(let l, _) = tv.value else { failed("tree view: not a node") }
        left = l
    }
    guard case .node(let m, let r) = left.value, case .leaf(let ms) = m.value, case .leaf(let rs) = r.value else {
        failed("tree view subtree")
    }
    expectEqual([String(ms), String(rs)], ["r", "m"], "subtree view outlives its tree view")
    let tail: Tree.View
    do { tail = Roc.forestView(forest)[1] }
    guard case .node(_, let deeper) = tail.value, case .node(let leaf, _) = deeper.value,
        case .leaf(let text) = leaf.value
    else { failed("forest view") }
    expectEqual(String(text), leafText, "slice element view outlives its list view")
}
Accounting.check("tree views")

// Dec <-> Decimal is exact across the whole i128 range.
let decMax = RocDec(lo: UInt64.max, hi: UInt64(Int64.max))
let decMin = RocDec(lo: 0, hi: UInt64(bitPattern: Int64.min))
for (dec, text) in [
    (decMax, "170141183460469231731.687303715884105727"),
    (decMin, "-170141183460469231731.687303715884105728"),
] {
    let decimal = RocCore.readDec(dec)
    expectEqual(decimal, Decimal(string: text)!, "read Dec \(text)")
    let back = RocCore.makeDec(decimal)
    expectEqual([back.lo, back.hi], [dec.lo, dec.hi], "write Dec \(text)")
}
print("ok dec")

// The accounting itself: a double free fails the run. A Decimal Dec can't hold fails it too.
// An opaque box in a record field: Swift owns it between calls and passes it back once. A typed
// box (`Held`) is noncopyable, so these are locals (a global cannot be consumed).
do {
    let started = Roc.heldStart("a name longer than twenty-three bytes")
    expectEqual(started.count, 0, "held start count")
    expectEqual(started.log, Array("a name longer than twenty-three bytes".utf8), "held start log")
    let stepped = Roc.heldStep(started.held, 7)
    let again = Roc.heldStep(stepped.held, 9)
    expectEqual(again.count, 2, "held step count")
    expectEqual(again.log, [7, 9], "held step log")
    // A lent box: the call takes a reference of its own, so the holder still has the box, and the
    // name it read is shared, not moved out. The accounting below finds any reference lost or left.
    expectEqual(Roc.heldName(lending: again.held), "a name longer than twenty-three bytes", "held name, lent")
    expectEqual(Roc.heldName(lending: again.held), "a name longer than twenty-three bytes", "held name, lent again")
    Roc.heldDrop(again.held)
}
Accounting.check("opaque box in a record")

// A generic named record held boxed at one instantiation and read by value at another: what is
// behind a box is never named, so the one read keeps its plain name, `Labelled`.
let split = Roc.labelledSplit("a label longer than twenty-three bytes")
let plain: Labelled = split.plain
expectEqual(
    plain, Labelled(label: "a label longer than twenty-three bytes", value: "a label longer than twenty-three bytes!"),
    "labelled, by value")
Roc.labelledDrop(split.held.pointer)
Accounting.check("a generic record boxed elsewhere")

// The same box inside a tag union's record payload and a Try's Ok record.
switch Roc.heldMaybe("a name longer than twenty-three bytes") {
case .has(let count, let held):
    expectEqual(count, 0, "held maybe count")
    Roc.heldDrop(held)
case .hasnt:
    fatalError("held maybe: want Has")
}
switch Roc.heldTry("a name longer than twenty-three bytes") {
case .success(let ok):
    expectEqual(ok.count, 0, "held try count")
    Roc.heldDrop(ok.held)
case .failure(let error):
    fatalError("held try: \(error)")
}
Accounting.check("opaque box in a union and a Try")

// A box of a named record is a Swift type of its own (`Held`, `Kept.Tally`): returned bare, lent
// and passed back to the one wrapper that takes it. run.sh's doors check that no other takes it.
do {
    let tally: Kept.Tally = Roc.keptStart(41)
    expectEqual(Roc.keptCount(lending: tally), 41, "kept count, lent")
    expectEqual(Roc.keptCount(lending: tally), 41, "kept count, lent again")
    Roc.keptDrop(tally)
}
Accounting.check("a typed box")

// A list of records holding typed boxes is a `RocMoving`: read in order, and made by
// consuming each element, in order.
do {
    let many = Roc.heldMany("a name longer than twenty-three bytes")
    expectEqual(many.helds.count, 3, "held many count")
    expectEqual(Roc.heldAllOrder(many), "0,1,2", "held many, given back in order")
}
Accounting.check("a list of typed boxes")

// A typed box dropped without being handed back is freed through its drop entry (`deinit`), alone
// or as an element of a dropped list: exactly once either way.
do { _ = Roc.keptStart(5) }
Accounting.check("a typed box dropped unpassed is freed")
do {
    let many = Roc.heldMany("a name longer than twenty-three bytes")
    expectEqual(many.helds.count, 3, "held many, to drop")
}
Accounting.check("a list of typed boxes dropped unpassed is freed")
#if DEBUG
    // Those were the only boxes this run dropped unpassed: the one, and the list's three.
    expectEqual(RocUnhanded.freed.load(ordering: .relaxed), 4, "typed boxes freed by their deinit")
    print("ok the deinit counts what it frees")
#endif

MemoInputTests.run()

switch CommandLine.arguments.dropFirst().first {
case "double-free":
    let block = roc_alloc(8, 8)
    roc_dealloc(block, 8)
    roc_dealloc(block, 8)
case "dec-precision": _ = RocCore.makeDec(Decimal(string: "0.0000000000000000001")!)
case "dec-range": _ = RocCore.makeDec(Decimal(string: "1e21")!)
default: break
}
