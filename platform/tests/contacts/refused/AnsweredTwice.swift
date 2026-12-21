// Refused: one question about access answered twice. A work box is noncopyable and each answer
// entry consumes it, so the second answer must not compile (run.sh checks that it does not, and
// why). Swift checks moves after type checking, so run.sh compiles this to SIL.
@MainActor
func answeredTwice(_ held: RocOpaqueBox, _ work: consuming AccessWork) {
    _ = Roc.contactsAccess(held.pointer, work, .full)
    _ = Roc.contactsAccess(held.pointer, work, .denied)
}
