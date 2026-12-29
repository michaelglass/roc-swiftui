// The memo's debug checks, the host's side; the slot they check is MemoSlot.swift's. In debug
// builds the selector is asked twice, and the remakes that changed nothing are counted; Roc's
// own check (`Memo.now`, checking) makes the data again when told `Same`. Release builds compile
// none of these in. Whether Roc checks is the app's to say, in an extension of its own
// (`checking(named:)`, from its launch values).

/// The host's debug checks on a memo. A memo is named as the platform entry that owns it names
/// it.
@MainActor
enum MemoChecks {
    /// The memo's input for this turn, asked of Roc by `select`. In debug builds it is asked a
    /// second time from the same source, and the app stops if the two are not the same memory:
    /// the selector builds a new value each turn.
    static func selected<Input: RocMemoInput>(
        memo name: String, _ select: () -> RocOwned<Input>
    ) -> RocOwned<Input> {
        let input = select()
        #if DEBUG
            let again = select()
            guard Input.sameMemory(input, again) else {
                fatalError(
                    "memo \(name): its selector builds a new value each turn, so the data is made on every turn. Pick a part the model holds (a field, or a record or tuple of fields); do not map, filter or concatenate in it."
                )
            }
        #endif
        return input
    }

    #if DEBUG
        /// Per memo, the turns told `moved` whose made data equalled the kept data (Roc's
        /// `Memo.turned` answered `Wasted`). It warns, never fails: a selector picking more than
        /// its function reads shows here.
        private(set) static var wastedRemakes: [String: Int] = [:]

        /// Counts a remake of memo `name` that made what was kept.
        static func wasted(memo name: String) {
            wastedRemakes[name, default: 0] += 1
        }
    #endif
}
