import Chrome
import Core
import Design
import Shell
import SwiftUI

struct ReleaseNotesCard: View {
    @Environment(\.appearance) private var appearance
    let state: ReleaseNoteState

    var body: some View {
        let notes = state.shown
        GlassSheet(mark: Text(verbatim: appearance.format("shell.releaseNotes.mark", AppIdentity.name)),
                   title: Text(verbatim: notes.first.map(heading) ?? ""),
                   action: appearance.text("shell.releaseNotes.done"),
                   onAction: { state.dismiss() }) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step24)) {
                ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                    VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step16)) {
                        if index > 0 {
                            Text(verbatim: heading(note))
                                .typeStyle(Tokens.TextStyle.captionEmphasis)
                                .foregroundStyle(appearance.color(\.inkTertiary))
                        }
                        ForEach(note.items, id: \.self) { item in
                            entry(item)
                        }
                    }
                }
            }
        }
    }

    private func heading(_ note: ReleaseNote) -> String {
        appearance.format("shell.releaseNotes.title", String(note.build), note.day.map { Format.day($0, locale: appearance.locale) } ?? note.date)
    }

    private func entry(_ item: ReleaseItem) -> some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            Text(verbatim: item.title)
                .typeStyle(Tokens.TextStyle.bodyEmphasis)
                .foregroundStyle(appearance.color(\.ink))
            Text(verbatim: item.text)
                .typeStyle(Tokens.TextStyle.body)
                .foregroundStyle(appearance.color(\.inkSecondary))
            if !item.place.isEmpty {
                Text(verbatim: item.place)
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(\.inkTertiary))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
