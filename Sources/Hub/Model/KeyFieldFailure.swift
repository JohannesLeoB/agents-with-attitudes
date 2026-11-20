import Core
import Foundation

public struct KeyFieldFailure: Error, Equatable, Sendable {
    let field: String

    public init(field: String) {
        self.field = field
    }
}
