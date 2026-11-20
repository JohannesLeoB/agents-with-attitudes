import Core
import Foundation

enum SyncEngine {
    enum Resolution {
        case restore
        case fail
    }

    static func key(_ connector: Connector.ID, _ capability: Capability) -> String {
        connector + "|" + capability.rawValue
    }

    static func isRunning<Keys: Sequence>(_ connector: Connector.ID, in running: Keys) -> Bool where Keys.Element == String {
        running.contains { $0.hasPrefix(connector + "|") }
    }

    static func resolution(capability: Capability, kind: FailureKind) -> Resolution {
        capability == .files || kind == .transient ? .restore : .fail
    }

    static func failureHint(for classification: Classification, connector: Connector.ID, current: ConnectorState?) -> Hint {
        if case .failed(let existing)? = current, existing.text == Hint.signInExpiredText { return existing }
        return HintEngine.hint(classification, fixIn: .connector(connector))
    }

    static func kinds(of capability: Capability) -> [DataKind] {
        DataKind.allCases.filter { $0.capability == capability }
    }
}
