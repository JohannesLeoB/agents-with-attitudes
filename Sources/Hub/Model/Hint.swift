import Core
import Foundation

public struct Hint: Equatable, Codable, Sendable {
    public static let signInExpiredText = "hub.hint.signin.expired"

    public let text: String
    public let detail: String?
    public let fixIn: SettingsTarget?
    public let kind: FailureKind?
    public let original: Original?

    public init(text: String, detail: String? = nil, fixIn: SettingsTarget? = nil, kind: FailureKind? = nil,
                original: Original? = nil) {
        self.text = text
        self.detail = detail
        self.fixIn = fixIn
        self.kind = kind
        self.original = original
    }

    public init(text: String, classification: Classification, fixIn: SettingsTarget? = nil) {
        self.init(text: text, detail: classification.detail, fixIn: fixIn, kind: classification.kind,
                  original: classification.original)
    }

    public static func failed(_ error: Error) -> Hint {
        Log.failure("ActionFailed", detail: String(describing: error))
        let kind = Classification.generic(error).kind
        return Hint(text: kind == .transient ? HintEngine.transientText : HintEngine.failedText)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(text: Self.currentText(try container.decode(String.self, forKey: .text)),
                  detail: try container.decodeIfPresent(String.self, forKey: .detail),
                  fixIn: try container.decodeIfPresent(SettingsTarget.self, forKey: .fixIn),
                  kind: try container.decodeIfPresent(FailureKind.self, forKey: .kind),
                  original: try container.decodeIfPresent(Original.self, forKey: .original))
    }

    private static let renamedTexts = [
        "hint.mail.noInlet": "mail.hint.noConnector",
        "hint.mail.notConnected": "mail.hint.notConnected",
        "hint.mail.capabilityMissing": "mail.hint.capabilityMissing",
        "hint.inlet.unknown": "hub.hint.connector.unknown",
    ]

    private static func currentText(_ stored: String) -> String {
        if let renamed = renamedTexts[stored] { return renamed }
        guard stored.hasPrefix("hint.") else { return stored }
        let rest = String(stored.dropFirst("hint.".count))
        for area in ["google", "microsoft"] where rest.hasPrefix(area + ".") {
            return area + ".hint." + rest.dropFirst(area.count + 1)
        }
        if rest.hasPrefix("imap.") || rest.hasPrefix("smtp.") { return "mail.hint." + rest }
        return "hub.hint." + rest
    }
}
