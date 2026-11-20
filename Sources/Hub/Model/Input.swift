import Core
import Foundation

public enum Input: Equatable, Sendable {
    public static let expectedAccountKey = "expectedAccount"
    static let renewsKey = "renews"

    case none
    case fields([Field.ID: String])

    var values: [Field.ID: String] {
        switch self {
        case .none: [:]
        case .fields(let values): values
        }
    }

    var renews: String? {
        let text = values[Self.renewsKey] ?? ""
        return text.isEmpty ? nil : text
    }

    var expectedAccount: String? {
        let text = (values[Self.expectedAccountKey] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
