import Chrome
import Design
import Stash
import SwiftUI

struct OptionalNumberField: View {
    let title: String
    var unit: String = ""
    @Binding var value: Double?
    @State private var text = ""

    var body: some View {
        HStack {
            TextField(title, text: $text)
                .onChange(of: text) { _, newValue in value = NumberText.parse(newValue) }
            if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
        }
        .onAppear { text = NumberText.format(value) }
    }
}
