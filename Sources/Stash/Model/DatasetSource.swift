import Foundation

public struct DatasetSource: Equatable, Sendable {
    public let name: String
    public let table: String
    public let columns: Int
    public let read: Date?
}
