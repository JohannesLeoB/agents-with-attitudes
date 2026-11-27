import Foundation

public struct SetupProblem: Sendable, Equatable {
    public let file: String
    public let path: String
    public let line: Int?
    public let column: Int?

    public init(file: String, path: String = "", line: Int? = nil, column: Int? = nil) {
        self.file = file
        self.path = path
        self.line = line
        self.column = column
    }
}
