import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantCitations: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let sources: [CitedSource]
    @Binding var open: Bool
    @Binding var lit: Int?

    var body: some View {
        CitedSources(sources: sources.map { CitedSources.Source(number: $0.number, title: $0.title, short: $0.short, detail: $0.detail) },
                     title: appearance.count("shell.assistantSources.count", sources.count),
                     showHelp: appearance.string("shell.assistantSources.show"), hideHelp: appearance.string("shell.assistantSources.hide"),
                     ink: surface.ink, field: surface.field, hot: surface.hot, open: $open, lit: $lit, pick: pick)
    }

    private func pick(_ number: Int) {
        guard let source = sources.first(where: { $0.number == number }) else { return }
        switch source.place {
        case .web(let address):
            if let url = URL(string: address) { NSWorkspace.shared.open(url) }
        case .file(let file):
            session?.preview(file)
        }
    }
}
