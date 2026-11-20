import Estimate
import Foundation
import Hub

struct PrivacySnapshot: Sendable, Equatable {
    var choices: PrivacyChoices
    var settings: PrivacySettings

    init(choices: PrivacyChoices = PrivacyChoices(), settings: PrivacySettings = PrivacySettings()) {
        self.choices = choices
        self.settings = settings
    }

    var assistantOff: Bool { choices.assistantOff }
    var chatFiles: Bool { choices.chatFiles }

    func shares(_ category: PrivacyCategory) -> Bool {
        settings.shares(category)
    }
}
