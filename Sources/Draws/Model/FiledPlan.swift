import Foundation

public struct FiledPlan: Equatable, Sendable {
    public let variant: Variant
    public let url: URL
    public let label: String

    public init(variant: Variant, url: URL, label: String) {
        self.variant = variant
        self.url = url
        self.label = label
    }
}
