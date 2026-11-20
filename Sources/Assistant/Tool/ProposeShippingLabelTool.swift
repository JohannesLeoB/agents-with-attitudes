import Foundation

public struct ProposeShippingLabelTool: ToolPort {
    static let link = "https://www.dhl.de/de/privatkunden/pakete-versenden/online-frankieren.html"

    public init() {}

    public static let toolName = "propose_shipping_label"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] {
        [ToolParameter("recipient", required: true), ToolParameter("street", required: true), ToolParameter("postal_code", required: true),
         ToolParameter("city", required: true), ToolParameter("country"), ToolParameter("weight_kg", kind: .number)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let label = ShippingLabel(recipient: input.text("recipient"), street: input.text("street"), postalCode: input.text("postal_code"),
                                  city: input.text("city"), country: input.text("country"), weightKg: input.number("weight_kg"),
                                  link: Self.link)
        guard label.recipient.isEmpty == false, label.street.isEmpty == false, label.city.isEmpty == false else {
            return .failure("assistant.shipping.noAddress")
        }
        let weight = label.weightKg.map { " \u{00B7} \(StockPairEngine.number($0) ?? "") kg" } ?? ""
        let card = Proposal(action: .shippingLabel(label), title: label.recipient + weight,
                            detail: label.address.replacingOccurrences(of: "\n", with: ", "))
        return ToolResult(.make("assistant.shipping.waiting", label.recipient), cards: [.proposal(card)])
    }
}
