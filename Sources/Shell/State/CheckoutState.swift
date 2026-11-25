import Foundation
import Observation

@MainActor
@Observable
public final class CheckoutState {
    public private(set) var targets: [CheckoutTarget] = []

    public init() {}

    public func register(_ target: CheckoutTarget) {
        targets.removeAll { $0.id == target.id }
        targets.append(target)
    }
}
