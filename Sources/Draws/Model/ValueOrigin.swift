import Core
import Foundation

public enum ValueOrigin: String, Codable, CaseIterable, Sendable, RawFallback {
    case typed
    case assistant
    case sketch
    case unknown

    public static let fallback = ValueOrigin.unknown
}
