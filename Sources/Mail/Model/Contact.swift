import Foundation

public struct Contact: Identifiable, Equatable, Sendable, Codable {
    public var id: String
    public var name: String
    public var address: String
}
