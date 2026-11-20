import Foundation

public enum DuplicateEngine {
    private static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    public static func matches(for item: Item, in items: [Item]) -> [Item] {
        let name = normalized(item.name)
        let ean = normalized(item.ean)
        let number = normalized(item.manufacturerNumber)
        let maker = normalized(item.manufacturer)
        return items.filter { other in
            guard other.position != item.position else { return false }
            if !name.isEmpty, normalized(other.name) == name { return true }
            if !ean.isEmpty, normalized(other.ean) == ean { return true }
            if !number.isEmpty, normalized(other.manufacturerNumber) == number, normalized(other.manufacturer) == maker { return true }
            return false
        }
    }
}
