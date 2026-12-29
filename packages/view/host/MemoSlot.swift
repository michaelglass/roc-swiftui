// The platform's memo, the host's side. A screen declares a memo in Roc
// (`Memo.of(select, made)`); on each turn the platform hands the host one value for it, behind or
// showing with its input (`select` of the source), held as a `RocOwned` and opened with
// `cases()`. Only the showing case has an input, so only it can feed the screen's `MemoSlot`,
// which answers whether the input moved; Roc then keeps or makes the data (`Memo.now`). Behind,
// nothing is asked or made.
//
// Where a slot lives: beside the screen's held state, in the screen's host, and it goes when
// that state goes. A slot is not `Sendable`. Its input may be made on the thread Roc runs on and
// handed to another; dropping it releases the input on whatever thread drops it, which is safe
// when the glue changes refcounts atomically and the host's `roc_dealloc` frees from any thread.
// A guarded call (`…Guarded`) whose heap is thrown away after `roc_guard_unwind` would take a
// held input's memory with it: drop every slot first.

import Foundation

/// The input a screen's memo was last made from, held: one reference to each allocation it
/// holds, so nothing it reaches can be freed (and its address taken by a new value) or changed
/// in place while the slot holds it. Equal memory is then the same value.
///
/// It names no field of any input, so it cannot compare only part of one (the comparison is the
/// glue's, generated from the input's layout), and it compares only against what it holds.
struct MemoSlot<Input: RocMemoInput>: ~Copyable {
    /// The input the data was last made from, or none before the first showing.
    private var held: RocOwned<Input>?

    /// A slot holding nothing: its first input moves.
    init() { held = nil }

    /// Whether `input` is the same memory as the input held, as Roc's memo takes it (the glue's
    /// `Memo.Moved`). Same: `input` is dropped and the held one kept. Moved (or nothing held):
    /// the held one is dropped and `input` held.
    mutating func next(_ input: consuming RocOwned<Input>) -> Memo.Moved {
        if let before = held.take() {
            if Input.sameMemory(before, input) {
                held = consume before
                return .same
            }
        }
        held = consume input
        return .moved
    }
}
