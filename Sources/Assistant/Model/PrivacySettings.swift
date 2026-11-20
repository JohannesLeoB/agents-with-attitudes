import Estimate
import Foundation
import Hub

public struct PrivacySettings: Codable, Equatable, Sendable {
    public var disabled: Set<PrivacyCategory>

    init(disabled: Set<PrivacyCategory> = []) {
        self.disabled = disabled
    }

    static let closed = PrivacySettings(disabled: Set(PrivacyCategory.allCases))

    public func shares(_ category: PrivacyCategory) -> Bool {
        disabled.contains(category) == false
    }
}
