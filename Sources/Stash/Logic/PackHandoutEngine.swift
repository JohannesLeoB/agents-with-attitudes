import Foundation

public enum PackHandoutEngine {
    public static let separator = "---"

    public static func compose(base: String, order: PackOrder, vehicle: String?) -> String {
        var lines = fill(base, order: order).components(separatedBy: "\n")
        let block = header(order).components(separatedBy: "\n")
        if let rule = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == separator }) {
            lines.insert(contentsOf: [""] + block, at: rule + 1)
        } else {
            lines.insert(contentsOf: block + [""], at: 0)
        }
        var text = lines.joined(separator: "\n")
        if let name = order.vehicle, let vehicle {
            text = text.trimmingCharacters(in: .newlines) + "\n\n## " + StashText.string("stash.handout.vehicle", name) + "\n\n"
                + vehicle.trimmingCharacters(in: .newlines) + "\n"
        }
        return text
    }

    public static func header(_ order: PackOrder) -> String {
        let values = order.values.filter { !$0.value.isEmpty }.map { "- " + $0.key + ": " + $0.value }
        return (["## " + StashText.string("stash.handout.order"), ""] + values + ["", StashText.string("stash.handout.copyValues"), ""])
            .joined(separator: "\n")
    }

    public static func fill(_ base: String, order: PackOrder) -> String {
        var text = base
        for (key, value) in order.values where !value.isEmpty {
            text = text.replacingOccurrences(of: "{{" + key + "}}", with: value)
        }
        let known = Dictionary(order.values.filter { !$0.value.isEmpty }.map { ($0.key, $0.value) }, uniquingKeysWith: { first, _ in first })
        return text.components(separatedBy: "\n").map { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("- "), trimmed.hasSuffix(">") else { return line }
            let body = trimmed.dropFirst(2)
            guard let colon = body.firstIndex(of: ":") else { return line }
            let key = body[..<colon].trimmingCharacters(in: .whitespaces)
            let rest = body[body.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            guard let value = known[key], rest.hasPrefix("<") else { return line }
            let indent = line.prefix { $0 == " " || $0 == "\t" }
            return indent + "- " + key + ": " + value
        }.joined(separator: "\n")
    }
}
