import Chrome
import Core
import Design
import Stash
import SwiftUI

struct SourceProfileEditor: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let id: String
    let close: () -> Void
    private let original: SourceMapping?
    @State private var mapping: SourceMapping?
    @State private var failure: String?

    init(shelf: DatasetShelf, id: String, close: @escaping () -> Void) {
        self.shelf = shelf
        self.id = id
        self.close = close
        original = shelf.profile(of: id)
        _mapping = State(initialValue: original)
    }

    private var name: String { shelf.datasets.first { $0.id == id }?.name ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                Text(verbatim: appearance.format("settings.profile.title", name))
                    .typeStyle(Tokens.TextStyle.title)
                    .foregroundStyle(appearance.color(\.ink))
                if let mapping {
                    Text(verbatim: [mapping.source, mapping.table].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
                        .typeStyle(Tokens.TextStyle.caption)
                        .foregroundStyle(appearance.color(\.inkTertiary))
                }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.bottom, CGFloat(Tokens.Spacing.step12))
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array((mapping?.columns ?? []).enumerated()), id: \.element.id) { index, column in
                        SourceColumnRow(column: column) { assign($0, at: index) }
                    }
                }
            }
            .frame(maxHeight: .infinity)
            BlockNote(text: appearance.text("settings.profile.note"))
            if let failure { BlockNote(text: Text(verbatim: failure)) }
            HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("common.cancel"), kind: .plain, action: close)
                TextButton(label: appearance.text("settings.profile.save"), kind: .accent, disabled: mapping == original) {
                    do {
                        if let mapping { try shelf.saveProfile(mapping, for: id) }
                        close()
                    } catch {
                        failure = Format.join([appearance.string("stash.profile.unsaved"), appearance.say(Phrase(error))])
                    }
                }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step12))
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step20))
        .frame(minWidth: CGFloat(Tokens.Size.wideSheetMinWidth), minHeight: CGFloat(Tokens.Size.previewMinHeight), alignment: .topLeading)
        .background(appearance.color(\.lane))
    }

    private func assign(_ role: SourceRole, at index: Int) {
        mapping = mapping?.assigning(role, at: index)
    }
}
