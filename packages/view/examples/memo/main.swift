// The memo example's host: the screen held as an opaque box and its memo's input in a
// `MemoSlot`. Each turn asks Roc for the input, lent the box, and tells Roc whether it moved;
// Roc keeps the sum or makes it again. Prints what each turn shows and what it did with the sum.
import Foundation

/// The screen, started: it owns Roc's model and drops it when it goes.
@MainActor
final class SumScreen {
    /// The model and the sum last made, in Roc's box.
    private var held: RocOpaqueBox
    /// The input the sum was last made from.
    private var slot = MemoSlot<Numbers>()

    /// The screen at start, labelled `label`, summing `numbers`; `checking` says whether Roc's
    /// debug check runs.
    init(checking: Memo.Checking, label: String, numbers: [UInt64]) {
        held = RocOpaqueBox(taking: Roc.screenStart(checking, label, numbers))
    }

    /// The screen goes: its box goes back to Roc, the only way to free it.
    isolated deinit { Roc.screenDrop(held.pointer) }

    // readme: turn
    /// A turn: the memo's input asked for (twice in a debug build, which stops if the selector
    /// builds a new value), the slot told it, and Roc's sum kept or made. What the screen shows.
    func turn() -> (shown: String, turned: Memo.Turned) {
        let input = MemoChecks.selected(memo: "sum") { Roc.screenInputOwned(lending: held) }
        let step = Roc.screenTurn(held.pointer, slot.next(input))
        held = step.held
        #if DEBUG
            if step.turned == .wasted { MemoChecks.wasted(memo: "sum") }
        #endif
        return (step.shown, step.turned)
    }
    // readme: end

    /// A number added to the screen's numbers.
    func add(_ number: UInt64) {
        held = RocOpaqueBox(taking: Roc.screenAdd(held.pointer, number))
    }

    /// The screen's label changed.
    func rename(_ label: String) {
        held = RocOpaqueBox(taking: Roc.screenRename(held.pointer, label))
    }
}

/// Three turns: the first makes the sum, a new label keeps it, a new number makes it again.
@MainActor
func run() {
    let screen = SumScreen(checking: .checking("sum"), label: "Sum", numbers: [1, 2, 3])
    for step in [{}, { screen.rename("Total") }, { screen.add(4) }] {
        step()
        let (shown, turned) = screen.turn()
        print("\(shown) (\(turned))")
    }
}

MainActor.assumeIsolated { run() }
