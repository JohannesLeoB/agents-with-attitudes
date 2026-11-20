import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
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

    func string(_ appearance: Appearance) -> String {
        switch self {
        case .key(let key): appearance.string(key)
        case .verbatim(let value): value
        }
    }
}
