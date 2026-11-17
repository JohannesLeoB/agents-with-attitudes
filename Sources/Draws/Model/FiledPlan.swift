import Foundation

public struct FiledPlan: Equatable, Sendable {
    public let edition: Edition
    public let url: URL
    public let label: String

    public init(edition: Edition, url: URL, label: String) {
        self.edition = edition
        self.url = url
        self.label = label
    }
}
