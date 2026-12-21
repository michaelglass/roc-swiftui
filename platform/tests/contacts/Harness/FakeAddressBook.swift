// An address book for tests: access as the test sets it, iOS's prompt answered as the test
// says, the contacts it holds, and a count of each call, so a test can say what was asked.

@MainActor
final class FakeAddressBook: AddressBookService {
    /// How the person meets iOS's prompt: answers it, leaving access as given (when it was
    /// `notDetermined`, as iOS does), or leaves it up for good.
    enum Prompt {
        case answered(AddressBook.Status)
        case leftUp
    }

    /// Access now.
    var access: AddressBook.Status
    let prompt: Prompt
    /// The prompts left up: held, never resumed, so the task asking waits for good.
    private var waiting: [CheckedContinuation<AddressBook.Status, Never>] = []
    /// What a read gives while access allows it (else it is refused with the access).
    enum Reading {
        /// The contacts, at the reach access gives.
        case contacts([AddressBook.Contact])
        /// Refused anyway: access was taken away after the check.
        case refused(AddressBook.Refusal)
        case failed(String)
    }

    let reading: Reading
    private(set) var checks = 0
    private(set) var asks = 0
    private(set) var reads = 0

    init(
        _ access: AddressBook.Status, prompt: Prompt = .answered(.denied),
        reading: Reading = .contacts([])
    ) {
        self.access = access
        self.prompt = prompt
        self.reading = reading
    }

    func status() -> AddressBook.Status {
        checks += 1
        return access
    }

    func ask() async -> AddressBook.Status {
        asks += 1
        switch prompt {
        case .answered(let given):
            if access == .notDetermined { access = given }
            return access
        case .leftUp:
            return await withCheckedContinuation { waiting.append($0) }
        }
    }

    func read() async -> AddressBook.Fetched {
        reads += 1
        switch (access, reading) {
        case (.full, .contacts(let contacts)): return .read(contacts: contacts, reach: .all)
        case (.limited, .contacts(let contacts)): return .read(contacts: contacts, reach: .chosen)
        case (.full, .refused(let refusal)), (.limited, .refused(let refusal)): return .refused(refusal)
        case (.full, .failed(let why)), (.limited, .failed(let why)): return .failed(why)
        case (.notDetermined, _): return .refused(.notDetermined)
        case (.restricted, _): return .refused(.restricted)
        case (.denied, _): return .refused(.denied)
        }
    }
}
