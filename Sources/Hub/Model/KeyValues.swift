import Core
import Foundation

public struct KeyValues: Sendable {
    let values: [String: String]

    public init(values: [String: String]) {
        self.values = values
    }

    public subscript(id: String) -> String { values[id] ?? "" }
}
