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

    /// Every contact the app may see, with only the fields Roc's `Contact` holds, in iOS's words.
    nonisolated private static func readAll(_ reach: AddressBook.Reach) -> AddressBook.Fetched {
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor,
        ]
        var read: [AddressBook.Card] = []
        do {
            try CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
                read.append(card(contact))
            }
        } catch {
            return .failed(error.localizedDescription)
        }
        return .read(cards: read, reach: reach)
    }

    /// A contact in iOS's words, read from a contact fetched with the keys `readAll` asks for. The
    /// birthday goes to Roc as iOS holds it, each part given or left out: Roc parses it, once.
    nonisolated static func card(_ contact: CNContact) -> AddressBook.Card {
        let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
        return AddressBook.Card(
            addresses: contact.postalAddresses.map(address),
            birthday: dated(contact.birthday),
            emails: contact.emailAddresses.map { $0.value as String },
            id: AddressBook.ContactId(id: contact.identifier),
            name: name.isEmpty ? .unnamed : .named(name),
            phones: contact.phoneNumbers.map { $0.value.stringValue })
    }

    /// A birthday's date parts as iOS holds them (`CNContact.birthday`), unchecked: a month and day
    /// with no year leave the year out.
    nonisolated static func dated(_ birthday: DateComponents?) -> AddressBook.Dated {
        guard let birthday else { return .undated }
        return .parts(day: part(birthday.day), month: part(birthday.month), year: part(birthday.year))
    }

    nonisolated private static func part(_ number: Int?) -> AddressBook.Part {
        number.map { .given(Int64($0)) } ?? .absent
    }

    /// A postal address with its fields as iOS gives them, and its label.
    nonisolated private static func address(_ labelled: CNLabeledValue<CNPostalAddress>) -> AddressBook.PostalAddress {
        let address = labelled.value
        return AddressBook.PostalAddress(
            city: address.city, country: address.country, isoCountryCode: address.isoCountryCode,
            label: label(labelled.label), postalCode: address.postalCode, state: address.state,
            street: address.street, subAdministrativeArea: address.subAdministrativeArea,
            subLocality: address.subLocality)
    }

    /// iOS's own labels by their constants, the same in every language; one the person wrote as
    /// iOS shows it.
    nonisolated static func label(_ label: String?) -> AddressBook.Label {
        switch label {
        case nil: .unlabelled
        case CNLabelHome: .home
        case CNLabelWork: .work
        case CNLabelSchool: .school
        case CNLabelOther: .other
        case let written?: .custom(CNLabeledValue<CNPostalAddress>.localizedString(forLabel: written))
        }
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
