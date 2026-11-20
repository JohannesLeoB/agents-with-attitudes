import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

public enum MenuEntry: Identifiable {
    case row(MenuItem)
    case head(id: String, label: Text)
    case separator(id: String)

    public var id: String {
        switch self {
        case .row(let row): row.id
        case .head(let id, _): id
        case .separator(let id): id
        }
    }
}

public struct MenuItem: Identifiable {
    public let id: String
    let label: Text
    let meta: Text?
    let checked: Bool
    let glyph: Icon?
    let danger: Bool
    let action: () -> Void

    public init(id: String, label: Text, meta: Text? = nil, checked: Bool = false, glyph: Icon? = nil, danger: Bool = false,
                action: @escaping () -> Void) {
        self.id = id
        self.label = label
        self.meta = meta
        self.checked = checked
        self.glyph = glyph
        self.danger = danger
        self.action = action
    }
}
