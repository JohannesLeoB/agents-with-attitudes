import Core
import Foundation

public enum PersonName {
    public static func initials(_ name: String) -> String {
        Initials.from(name)
    }

    static func display(_ raw: String) -> (name: String, address: String) {
        let entry = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = AddressListParser.parseMailbox(entry) else { return ("", entry) }
        let name = parsed.name ?? ""
        return (name.contains("@") && !name.contains(where: \.isWhitespace) ? "" : name, parsed.address)
    }
}
