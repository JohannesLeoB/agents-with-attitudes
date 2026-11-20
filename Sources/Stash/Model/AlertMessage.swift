import Foundation

public struct AlertMessage: Identifiable {
    public let id = UUID()
    public let title: Phrase
    public let text: Phrase

    public init(title: Phrase, text: Phrase) {
        self.title = title
        self.text = text
    }
}
