// The address book on iOS, through Apple's Contacts framework. The app's Info.plist must hold
// `NSContactsUsageDescription` (the words iOS shows in its prompt): `TreeApp` checks it at launch
// for an app that declares the service (`Service.usageKeys`).
import Contacts
import Foundation

/// The address book through Apple's Contacts framework.
@MainActor
final class LiveAddressBook: AddressBookService {
    /// How access stands now, as Contacts reports it.
    func status() -> AddressBook.Status {
        Self.status(CNContactStore.authorizationStatus(for: .contacts))
    }

    /// iOS's prompt, then how access stands.
    func ask() async -> AddressBook.Status {
        do {
            _ = try await CNContactStore().requestAccess(for: .contacts)
        } catch {
            // Refused (the person said no, or a restriction): the status says which.
        }
        return status()
    }

    /// The contacts the app may see, read off the main actor; refused when access allows no read.
    func read() async -> AddressBook.Fetched {
        // Reading is synchronous and can be slow: off the main actor. The reach is what access is
        // as the host reads: all of the address book, or the contacts the person chose.
        switch status() {
        case .full: await Task.detached { Self.readAll(.all) }.value
        case .limited: await Task.detached { Self.readAll(.chosen) }.value
        case .notDetermined: .refused(.notDetermined)
        case .restricted: .refused(.restricted)
        case .denied: .refused(.denied)
        }
    }

    /// Every contact the app may see, with only the fields Roc's `Contact` holds.
    nonisolated private static func readAll(_ reach: AddressBook.Reach) -> AddressBook.Fetched {
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
        ]
        var read: [AddressBook.Contact] = []
        do {
            try CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
                let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
                read.append(
                    AddressBook.Contact(
                        emails: contact.emailAddresses.map { $0.value as String },
                        id: AddressBook.ContactId(id: contact.identifier),
                        name: name.isEmpty ? .unnamed : .named(name),
                        phones: contact.phoneNumbers.map { $0.value.stringValue }))
            }
        } catch {
            return .failed(error.localizedDescription)
        }
        return .read(contacts: read, reach: reach)
    }

    /// Contacts' `status` in the glue's words. A status a later iOS adds reads as restricted.
    nonisolated static func status(_ status: CNAuthorizationStatus) -> AddressBook.Status {
        switch status {
        case .notDetermined: .notDetermined
        case .restricted: .restricted
        case .denied: .denied
        case .limited: .limited
        case .authorized: .full
        // A boundary: a status a later iOS adds. Read as restricted (no permission to read, nothing
        // to ask) until this maps it.
        @unknown default: .restricted
        }
    }
}
