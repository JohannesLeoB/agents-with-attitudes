import AppKit
import Chrome
import SwiftUI

enum PaneTitle {
    case key(String)
    case verbatim(String)

    func text(_ appearance: Appearance) -> Text {
        switch self {
        case .key(let key): appearance.text(key)
        case .verbatim(let value): Text(verbatim: value)
        }
    }

    func string(_ texts: Texts) -> String {
        switch self {
        case .key(let key): texts.string(key)
        case .verbatim(let value): value
        }
    }
}
