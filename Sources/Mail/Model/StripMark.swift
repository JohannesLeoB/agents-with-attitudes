import Foundation
import Hub
import Shell

public struct StripMark: Identifiable, Equatable, Sendable {
    public enum Run: Equatable, Sendable {
        case folder(String)
        case compose
        case row(String)
        case reply(String)
        case forward(String)
        case card(CardRef)
    }

    public let id: String
    public let face: MarkFace
    public let help: LabelText
    public let selected: Bool
    public let dot: Bool
    public var accent = false
    public let run: Run
}
