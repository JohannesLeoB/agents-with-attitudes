import Foundation

public struct CreatePackHandoutTool: ToolPort {
    private let packs: any PackPort

    public init(packs: any PackPort) {
        self.packs = packs
    }

    public static let toolName = "create_pack_handout"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var parameters: [ToolParameter] { [ToolParameter("pack"), ToolParameter("vehicle")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let vehicle = input.optionalText("vehicle")
        switch await packs.handout(pack: input.optionalText("pack"), vehicle: vehicle) {
        case .ready(let handout, let vehicles):
            guard handout.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
                return .failure("assistant.pack.handout.empty", handout.title)
            }
            var lines: [Phrase] = [
                .make("assistant.pack.handout.ready", handout.title, handout.version, handout.order, handout.target,
                      String(handout.text.count)),
            ]
            if vehicle == nil, vehicles.isEmpty == false {
                lines.append(.make("assistant.pack.handout.vehicles", Self.list(vehicles)))
            }
            return ToolResult(lines: lines, cards: [.handout(handout)])
        case .noPack(let installed):
            return ToolResult(installed.isEmpty
                ? .make("assistant.pack.handout.noneInstalled")
                : .make("assistant.pack.handout.noPack", Self.list(installed)))
        case .unknownPack(let asked, let installed):
            return ToolResult(.make("assistant.pack.handout.unknownPack", asked, Self.list(installed)))
        case .unknownVehicle(let asked, let vehicles):
            return ToolResult(.make("assistant.pack.handout.unknownVehicle", asked, Self.list(vehicles)))
        case .unrecorded(let title):
            return .failure("assistant.pack.handout.unrecorded", title)
        }
    }

    static func list(_ names: [String]) -> String {
        names.isEmpty ? "\u{2013}" : names.joined(separator: ", ")
    }
}
