import Foundation

public enum CellEngine {
    static let precisionTypes: Set<String> = ["currency", "percent", "number"]
    static let fileSeparator = "|"
    static let listSeparator = ", "

    public static func text(_ cell: Cell, field: FieldSchema?, names: [String: String] = [:]) -> String {
        switch cell {
        case .empty: ""
        case .text(let value): field?.linkedTable == nil ? value : names[value] ?? value
        case .number(let value): number(value, field: field)
        case .flag(let value): value ? "true" : "false"
        case .list(let items): items.map { text($0, field: field, names: names) }.joined(separator: listSeparator)
        case .files(let refs): refs.map(localName).joined(separator: fileSeparator)
        case .person(let name, let email): name.isEmpty ? email : name
        case .unreadable(let raw): raw
        }
    }

    public static func localName(_ ref: AttachmentRef) -> String {
        let safe = ref.filename.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: fileSeparator, with: "_")
        return "at_\(ref.id)_\(safe.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    static func number(_ value: Decimal, field: FieldSchema?) -> String {
        let plain = "\(value)"
        guard let field, precisionTypes.contains(field.type), let precision = field.precision, precision > 0 else { return plain }
        let parts = plain.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let fraction = parts.count > 1 ? String(parts[1]) : ""
        guard fraction.count < precision else { return plain }
        return String(parts[0]) + "." + fraction + String(repeating: "0", count: precision - fraction.count)
    }
}
