import Foundation

public struct CheckoutTarget: Identifiable {
    public let id: String
    public let label: @MainActor () -> String
    public let run: @MainActor ([CheckoutPiece]) -> Int

    public init(id: String, label: @escaping @MainActor () -> String, run: @escaping @MainActor ([CheckoutPiece]) -> Int) {
        self.id = id
        self.label = label
        self.run = run
    }
}
