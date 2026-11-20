import AppKit
import Design
import Shell
import SwiftUI

public struct SearchScope {
    let label: Text
    let help: Text
    let action: () -> Void

    public init(label: Text, help: Text, action: @escaping () -> Void) {
        self.label = label
        self.help = help
        self.action = action
    }
}

public struct LaneSearch: View {
    let search: HeadSearch
    @FocusState private var focused: Bool

    public init(search: HeadSearch) {
        self.search = search
    }

    public var body: some View {
        InputField(text: search.query, placeholder: search.placeholder, labelKey: search.labelKey, focus: $focused) {
            if let scope = search.scope {
                TextButton(label: scope.label, kind: .quiet, size: .compact, truncates: true, action: scope.action)
                    .help(scope.help)
            }
        }
        .onSubmit(search.submit)
        .onKeyPress(.escape) {
            search.toggle()
            return .handled
        }
        .task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.searchFocusDelay))
            focused = true
        }
    }
}
