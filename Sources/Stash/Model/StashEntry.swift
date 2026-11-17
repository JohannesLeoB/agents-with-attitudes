import Foundation

public struct StashEntry: Sendable, Hashable {
    public let dataset: String
    public let datasetName: String
    public let position: Int
    public let name: String
    public let group: String
    public let width: Double?
    public let height: Double?
    public let depth: Double?
    public let image: URL?
    public let extras: [String: String]

    public func extra(_ column: String) -> String {
        extras[column] ?? extras.first { $0.key.lowercased() == column.lowercased() }?.value ?? ""
    }
}
