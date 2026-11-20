import Assistant
import Core
import Foundation
import Hub
import Mail

struct ContactSearchClient: GoogleContactsPort {
    let contacts: any ContactsFetchPort

    func search(query: String) async throws -> [GoogleContact] {
        do {
            return try await contacts.searchContacts(query: query).map {
                GoogleContact(displayName: $0.displayName, organization: $0.organization, email: $0.email,
                              phone: $0.phone)
            }
        } catch {
            throw GoogleFailureEngine.port(error)
        }
    }
}

extension ContactSearchClient: ContactFeedPort {
    func people() async throws -> [ContactPerson] {
        do {
            return try await contacts.allContacts().compactMap { contact in
                contact.email.map { ContactPerson(name: contact.displayName, address: $0) }
            }
        } catch {
            throw GoogleFailureEngine.port(error)
        }
    }
}
