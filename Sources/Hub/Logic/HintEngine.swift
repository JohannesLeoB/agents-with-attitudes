
public enum HintEngine {
    static let transientText = "hub.hint.provider.transient"
    static let failedText = "hub.hint.provider.failed"
    static let timeoutText = "hub.hint.probe.timeout"
    static let signInTimeoutText = "hub.hint.signin.timeout"
    static let unknownProviderText = "hub.hint.provider.unknown"
    static let unknownConnectorText = "hub.hint.connector.unknown"
    public static let unknownPortText = "hub.hint.port.unknown"
    static let unreadableText = "hub.hint.keychain.unreadable"
    static let unwritableText = "hub.hint.keychain.unwritable"
    static let keyFieldsInvalidText = "hub.hint.key.fields.invalid"
    static let keyRejectedText = "hub.hint.key.rejected"
    static let keyFailedText = "hub.hint.key.failed"
    static let accountMismatchText = "hub.hint.account.mismatch"

    public static func hint(_ classification: Classification, fixIn: SettingsTarget? = nil) -> Hint {
        let text: String
        switch classification.kind {
        case .transient: text = transientText
        case .signIn: text = Hint.signInExpiredText
        case .rejected: text = failedText
        }
        return Hint(text: text, classification: classification, fixIn: fixIn)
    }
}
