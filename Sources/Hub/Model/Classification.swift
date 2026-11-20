import Core
import Foundation

public struct Classification: Equatable, Sendable {
    public var kind: FailureKind
    public var original: Original

    public init(kind: FailureKind, original: Original) {
        self.kind = kind
        self.original = original
    }

    public var detail: String? {
        if let text = original.text, !text.isEmpty { return text }
        return original.status.map { "HTTP \($0)" }
    }

    public static func generic(_ error: Error) -> Classification {
        if let url = error as? URLError {
            return Classification(kind: .transient, original: Original(
                provider: "network", code: "URLError." + String(url.code.rawValue), text: url.localizedDescription,
                extra: ["domain": URLError.errorDomain]))
        }
        return Classification(kind: .rejected, original: Original(provider: "unknown", text: String(describing: error)))
    }
}
