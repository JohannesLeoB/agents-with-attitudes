import Foundation

public struct FiledPlan: Equatable, Sendable {
    public let variant: Variant
    public let style: DrawingStyle?
    public let layout: String?
    public let url: URL
    public let label: String

    public init(variant: Variant, style: DrawingStyle?, layout: String?, url: URL, label: String) {
        self.variant = variant
        self.style = style
        self.layout = layout
        self.url = url
        self.label = label
    }
}
