import Foundation

public struct CheckoutTarget: Identifiable {
    public let id: String
    public let needs: [CheckoutNeed]
    public let label: @MainActor () -> String
    public let run: @MainActor ([CheckoutPiece]) async -> CheckoutResult

    public init(id: String, needs: [CheckoutNeed] = [], label: @escaping @MainActor () -> String,
                run: @escaping @MainActor ([CheckoutPiece]) async -> CheckoutResult) {
        self.id = id
        self.needs = needs
        self.label = label
        self.run = run
    }

    public func refusal(of piece: CheckoutPiece) -> CheckoutNeed? {
        needs.first { !piece.meets($0) }
    }

    @MainActor
    public func take(_ pieces: [CheckoutPiece]) async -> (result: CheckoutResult, refused: [CheckoutNeed: Int]) {
        let fitting = pieces.filter { refusal(of: $0) == nil }
        let refused = Dictionary(grouping: pieces.compactMap(refusal), by: \.self).mapValues(\.count)
        return (fitting.isEmpty ? CheckoutResult(taken: 0) : await run(fitting), refused)
    }
}
