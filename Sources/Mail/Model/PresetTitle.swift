import Foundation
import Hub

enum PresetTitle: Equatable, Sendable {
    case key(String)
    case verbatim(String)

    var text: String {
        switch self {
        case .key(let key): key
        case .verbatim(let text): text
        }
    }
}
