import Foundation
import Core
import Observation

@MainActor @Observable
public final class ContactState {
    public private(set) var items: [Contact] = []
    public private(set) var unreadable = false
    public var editing: String?

    @ObservationIgnored private let book: (any ContactBookPort)?

    public init(book: (any ContactBookPort)? = nil) {
        self.book = book
        do {
            items = try book?.load() ?? []
        } catch {
            unreadable = true
            Log.failure("ContactsUnreadable", detail: String(describing: error))
        }
    }

    func contact(_ address: String) -> Contact? {
        items.first { $0.address.lowercased() == address.lowercased() }
    }

    func save(name: String, address: String) -> ToastKind {
        let shown = name.isEmpty ? address : name
        if contact(address) != nil { return .contactExists(shown) }
        return commit(items + [Contact(id: UUID().uuidString, name: name, address: address)]) ?? .contactSaved(shown)
    }

    public func edit(_ id: String, name: String? = nil, address: String? = nil) -> ToastKind? {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        var next = items
        if let name { next[index].name = name }
        if let address { next[index].address = address }
        return commit(next)
    }

    public func remove(_ id: String) -> ToastKind {
        if let failure = commit(items.filter { $0.id != id }) { return failure }
        if editing == id { editing = nil }
        return .contactRemoved
    }

    public func add() -> ToastKind? {
        let added = Contact(id: UUID().uuidString, name: "", address: "")
        if let failure = commit(items + [added]) { return failure }
        editing = added.id
        return nil
    }

    private func commit(_ next: [Contact]) -> ToastKind? {
        guard !unreadable else { return .contactsUnreadable }
        do {
            try book?.save(next)
        } catch {
            Log.failure("ContactsUnsaved", detail: String(describing: error))
            return .contactsUnsaved
        }
        items = next
        return nil
    }
}
