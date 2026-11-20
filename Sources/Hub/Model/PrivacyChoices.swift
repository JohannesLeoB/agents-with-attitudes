import Foundation

public struct PrivacyChoices: Equatable, Sendable {
    public var loadImages = false
    public var assistantOff = false
    public var chatFiles = true

    public init(loadImages: Bool = false, assistantOff: Bool = false, chatFiles: Bool = true) {
        self.loadImages = loadImages
        self.assistantOff = assistantOff
        self.chatFiles = chatFiles
    }
}
