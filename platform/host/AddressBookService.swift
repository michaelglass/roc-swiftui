/// The address book as the generic host asks it (`TreeApp.perform`): how access stands, iOS's
/// prompt, and a read of the contacts. The live one is `LiveAddressBook` (iOS); tests hand a fake.
/// Each answers in iOS's words (`AddressBook.Status`, `AddressBook.Fetched`, the glue's); Roc turns
/// them into what the app reads.
@MainActor
protocol AddressBookService {
    /// How access stands now. Shows no prompt.
    func status() -> AddressBook.Status
    /// iOS's prompt, then how access stands. iOS shows the prompt once per install; after that
    /// it answers at once with access as it stands.
    func ask() async -> AddressBook.Status
    /// The contacts the app may see; refused, with access as it now stands; or failed.
    func read() async -> AddressBook.Fetched
}
