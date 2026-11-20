import AppKit
import Design
import Shell
import SwiftUI

public struct HeadSearch {
    let query: Binding<String>
    let active: Bool
    let placeholder: Text
    let labelKey: String
    let scope: SearchScope?
    let toggle: () -> Void
    let submit: () -> Void

    public init(query: Binding<String>, active: Bool, placeholder: Text, labelKey: String,
                scope: SearchScope? = nil, toggle: @escaping () -> Void, submit: @escaping () -> Void) {
        self.query = query
        self.active = active
        self.placeholder = placeholder
        self.labelKey = labelKey
        self.scope = scope
        self.toggle = toggle
        self.submit = submit
    }
}
