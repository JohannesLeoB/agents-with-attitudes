import Design
import SwiftUI

/// A small dialog that asks for one name; Return takes it, an empty name is not offered.
public struct NameSheet: View {
    @Environment(\.appearance) private var appearance
    let title: Text
    let labelKey: String
    let action: Text
    let onClose: () -> Void
    let onDone: (String) -> Void
    @State private var name: String

    public init(title: Text, name: String = "", labelKey: String, action: Text, onClose: @escaping () -> Void, onDone: @escaping (String) -> Void) {
        self.title = title
        self.labelKey = labelKey
        self.action = action
        self.onClose = onClose
        self.onDone = onDone
        _name = State(initialValue: name)
    }

    private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    public var body: some View {
        DialogSheet(title: title, action: action, enabled: !clean.isEmpty, onClose: onClose, onAction: done) {
            FieldRow(label: appearance.text(labelKey), line: false) {
                ValueField(text: $name, labelKey: labelKey) { done() }
            }
        }
    }

    private func done() {
        guard !clean.isEmpty else { return }
        onDone(clean)
    }
}
