import Foundation

/// Memo inputs: `RocOwned` holds exactly one reference to a Roc value, and `sameMemory` tells
/// two values apart by their memory, field by field in the generated layout. The fixture's
/// `memo_fixture(which)` (glue/typed/app.roc) builds every heap field from a top-level constant
/// (static data, at one address), so two calls share the memory of every field but the one
/// `which` moves.
enum MemoInputTests {
    static func run() {
        testEachFieldMovedAloneDiffers()
        testTwoCallsMovingNothingAreSame()
        testTheSameValueIsSame()
        testAnEqualCopyAtANewAddressDiffers()
        testOwnedReleasesItsOneRefcount()
        testASmallStrBuiltTwoWays()
        testEveryDeclaredShape()
        testCasesHoldThePayloadAlone()
    }

    /// A held union opens into its cases (`cases()`): the payload, held on its own, keeps one
    /// reference to each allocation once the union has gone, and goes without a leak.
    static func testCasesHoldThePayloadAlone() {
        let large = "a large string the host hands over, so it is on the heap"
        switch Roc.memoShownOwned("").cases() {
        case .hidden: break
        case .shown: failed("memo cases: no text is Hidden")
        }
        Accounting.check("memo cases, hidden")
        // `large` is the payload's one heap allocation (of boxed, items, large, nested.inner).
        let shown = Roc.memoShownOwned(large)
        let again = Roc.memoShownOwned(large)
        switch shown.cases() {
        case .hidden: failed("memo cases: text is Shown")
        case .shown(let payload):
            // The union's reference went with it: the payload's own is the one left.
            expectEqual(payload.rocRefcounts, [0, 0, 1, 0], "memo cases: the payload's references")
            expectEqual(Accounting.live > 0, true, "memo cases: the payload outlives the union")
            switch again.cases() {
            case .hidden: failed("memo cases: text is Shown, again")
            case .shown(let other):
                expectEqual(MemoShapes.sameMemory(payload, other), false, "memo cases: another value is other memory")
                let kept = payload.retained()
                expectEqual(MemoShapes.sameMemory(kept, payload), true, "memo cases: the payload is itself")
            }
        }
        Accounting.check("memo cases, shown")
    }

    static func fixture(_ which: UInt8) -> RocOwned<MemoShapes> { Roc.memoFixtureOwned(which) }

    /// `memo_fixture`'s fields, in the order its argument moves them (field-name order).
    static let fields = ["boxed", "flag", "items", "large", "n", "nested", "small"]

    static func testEachFieldMovedAloneDiffers() {
        // The value type's properties are its fields: one the fixture does not move fails here.
        // (Its `boxed` is an opaque box that Roc made static, so reading it takes nothing.)
        let declared = Mirror(reflecting: MemoShapes(rocValue: roc_memo_fixture(0))).children.map { $0.label ?? "" }
        expectEqual(declared, fields, "memo fixture fields")
        // Each field, then `flag`'s payload with its tag unmoved.
        for (index, name) in (fields + ["flag's payload"]).enumerated() {
            let a = fixture(0)
            let b = fixture(UInt8(index + 1))
            guard !MemoShapes.sameMemory(a, b) else { failed("memo: \(name) moved alone but compared same") }
        }
        Accounting.check("memo each field moved alone")
    }

    /// The control for the test above: what does not move compares same across calls, so a
    /// field left out of the comparison would make its moved-alone case compare same.
    static func testTwoCallsMovingNothingAreSame() {
        expectEqual(MemoShapes.sameMemory(fixture(0), fixture(0)), true, "memo: two calls moving nothing")
        Accounting.check("memo nothing moved")
    }

    static func testTheSameValueIsSame() {
        let a = fixture(0)
        let b = a.retained()
        expectEqual(MemoShapes.sameMemory(a, b), true, "memo: a value and its retained owner")
        let c = Roc.memoFixtureCopiedOwned(0)
        let d = c.retained()
        expectEqual(MemoShapes.sameMemory(c, d), true, "memo: an allocated value and its retained owner")
        _ = consume d
        _ = consume c
        Accounting.check("memo same value")
    }

    static func testAnEqualCopyAtANewAddressDiffers() {
        let copy = Roc.memoFixtureCopiedOwned(0)
        expectEqual(MemoShapes.sameMemory(fixture(0), copy), false, "memo: an equal copy at new addresses")
        _ = consume copy
        Accounting.check("memo equal copy")
    }

    static func testOwnedReleasesItsOneRefcount() {
        // The allocations a MemoShapes holds directly: `boxed`, `items`, `large`, `nested.inner`
        // (`small` is small, and `flag` holds none). Static data's refcount is 0.
        expectEqual(fixture(0).rocRefcounts, [0, 0, 0, 0], "memo static refcounts")
        let a = Roc.memoFixtureCopiedOwned(0)
        expectEqual(a.rocRefcounts, [1, 1, 1, 1], "memo owned refcounts")
        let b = a.retained()
        expectEqual(a.rocRefcounts, [2, 2, 2, 2], "memo retained refcounts")
        _ = consume b
        expectEqual(a.rocRefcounts, [1, 1, 1, 1], "memo refcounts once the retained owner goes")
        expectEqual(Accounting.live > 0, true, "memo owner still holds its allocations")
        _ = consume a
        Accounting.check("memo owned releases")
    }

    /// The same short text built at run time three ways. A
    /// small string compares by its text, so bytes Roc leaves after it cannot matter; a short
    /// text Roc keeps as a large string's slice is other memory, which costs a remake, never a
    /// wrong answer. Recorded so a nightly that changes it is noticed (glue/README.md).
    static func testASmallStrBuiltTwoWays() {
        let ways = [("joined", true), ("trimmed", true), ("a large string's end dropped", false)]
        for (how, (name, same)) in ways.enumerated() {
            let built = Roc.memoFixtureSmallBuiltOwned(UInt8(how))
            expectEqual(MemoShapes.sameMemory(fixture(0), built), same, "memo: \"small\" \(name)")
        }
        Accounting.check("memo small str built two ways")
    }

    /// Every other shape the glue declares, through a fixture that returns it (each makes or
    /// changes its argument, glue/typed/app.roc): an owner and its retained owner are the same
    /// memory; two equal values made apart are the same only when they hold nothing allocated
    /// (numbers, tags, small strings compare by value).
    static func testEveryDeclaredShape() {
        let big = "a string longer than twenty-three bytes"
        checkMemo("recursive union's boxes", apart: false) { Roc.treeOwned(.node(.leaf(big), .leaf("s"))) }
        checkMemo("small leaf", apart: true) { Roc.treeOwned(.leaf("s")) }
        let scalars = Scalars(b: true, d: 1.5, f: 2.5, i32: -3, i64: -4, i8: -5, u16: 6, u64: 7)
        checkMemo("scalars", apart: true) { Roc.scalarsOwned(scalars) }
        checkMemo("tags without payloads", apart: true) { Roc.colorOwned(.green) }
        checkMemo("a tag's labels", apart: false) { Roc.shapeOwned(.labeled(a: "x", b: ["y"])) }
        checkMemo("a tag without a payload", apart: true) { Roc.shapeOwned(.plain) }
        checkMemo("a Dec payload", apart: true) { Roc.mixedOwned(.money(1.5)) }
        checkMemo("several payloads", apart: false) { Roc.mixedOwned(.words(big, "b", 1)) }
        checkMemo("one tag", apart: false) { Roc.onlyOwned(.only(big, 1)) }
        checkMemo("a Try's Ok", apart: true) { Roc.lookupOwned(3) }
        checkMemo("a Try's Err", apart: true) { Roc.lookupOwned(12) }
        checkMemo("a union in a record", apart: false) { Roc.kindedOwned(Kinded(kind: .labeled(big), name: "n")) }
        // Moved alone, by value: a number's bits (so 0.0 is not -0.0), an integer, a Dec, a tag,
        // a Try's tag.
        let moved = Scalars(b: true, d: 1.5, f: 2.5, i32: -3, i64: -4, i8: -5, u16: 6, u64: 8)
        expectEqual(
            MemoFloatResult.sameMemory(Roc.memoFloatOwned(0.0), Roc.memoFloatOwned(-0.0)), false, "memo: F64 bits moved"
        )
        expectEqual(
            MemoFloatResult.sameMemory(Roc.memoFloatOwned(0.0), Roc.memoFloatOwned(0.0)), true, "memo: F64 unmoved")
        expectEqual(Scalars.sameMemory(Roc.scalarsOwned(scalars), Roc.scalarsOwned(moved)), false, "memo: U64 moved")
        expectEqual(
            Mixed.sameMemory(Roc.mixedOwned(.money(1.5)), Roc.mixedOwned(.money(2.5))), false, "memo: Dec moved")
        expectEqual(Color.sameMemory(Roc.colorOwned(.green), Roc.colorOwned(.blue)), false, "memo: tag moved")
        expectEqual(LookupResult.sameMemory(Roc.lookupOwned(3), Roc.lookupOwned(0)), false, "memo: Ok to Err")
        Accounting.check("memo every declared shape")
    }

    /// An owner of `make()`'s value and its retained owner are the same memory; a second value
    /// `make()` builds apart is the same as the first exactly when `apart` says.
    static func checkMemo<T: RocMemoInput>(_ label: String, apart: Bool, _ make: () -> RocOwned<T>) {
        do {
            let a = make()
            let b = a.retained()
            expectEqual(T.sameMemory(a, b), true, "memo \(label): retained")
            let c = make()
            expectEqual(T.sameMemory(a, c), apart, "memo \(label): made apart")
        }
        Accounting.check("memo \(label)")
    }
}
