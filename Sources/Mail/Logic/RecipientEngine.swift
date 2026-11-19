import Core
import Foundation

enum RecipientEngine {
    private static let specials = CharacterSet(charactersIn: "()<>[]:;@\\,.\"")

    static func entry(name: String, address: String) -> String {
        let shown = name.trimmingCharacters(in: .whitespaces)
        guard !shown.isEmpty else { return address }
        guard shown.unicodeScalars.contains(where: { specials.contains($0) }) else { return shown + " <" + address + ">" }
        let escaped = shown.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return "\"" + escaped + "\" <" + address + ">"
    }

    static func parse(_ raw: String?) -> [Participant] {
        AddressListParser.split(raw ?? "").enumerated().map { index, entry in
            let parts = PersonName.display(entry)
            return Participant(id: index, name: parts.name, address: parts.address.isEmpty ? entry : parts.address)
        }
    }

    static func format(_ people: [Participant]) -> String? {
        let entries = people.map { entry(name: $0.name, address: $0.address) }
        return entries.isEmpty ? nil : entries.joined(separator: ", ")
    }

    static func summary(_ people: [Participant]) -> String {
        guard let first = people.first else { return "" }
        if people.count > NameLimit.recipientsInline { return first.first }
        return people.map(\.label).joined(separator: ", ")
    }
}

public enum NameLimit {
    public static let recipientsInline = 2
}
