// Refused: a read's answer sent back for a question about access. Each answer entry takes its
// own kind of work box, so this must not compile (run.sh checks that it does not, and why).
@MainActor
func wrongAnswer(_ held: RocOpaqueBox, _ effect: consuming HostEffect) -> Turn? {
    switch consume effect {
    case .readContacts(let work): Roc.contactsAccess(held.pointer, work, .full)
    case .checkContacts, .askContacts: nil
    }
}
