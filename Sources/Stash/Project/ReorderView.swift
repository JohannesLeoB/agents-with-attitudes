import AppKit
import SwiftData
import SwiftUI

struct ReorderView: View {
    let items: [Item]
    let projects: [Project]
    let projectLines: [ProjectLine]

    @Environment(AppState.self) private var app

    private var lines: [ReorderLine] {
        ReorderEngine.lines(items: items, projectShortages: ProjectEngine.shortages(items: items, projects: projects, lines: projectLines))
    }

    var body: some View {
        VStack(spacing: 0) {
            LaneHeader(title: "Nachbestellung", subtitle: lines.isEmpty ? "" : "\(lines.count) Artikel") {
                if !lines.isEmpty {
                    AlfaIconButton(symbol: "doc.on.doc", help: "Liste kopieren") { copy() }
                    AlfaIconButton(symbol: "square.and.arrow.down", help: "Liste speichern …") { save() }
                }
            }
            if lines.isEmpty {
                VStack(spacing: Tok.Space.step8) {
                    Image(systemName: "checkmark.circle").font(.system(size: 24, weight: .light)).foregroundStyle(Tok.C.mark)
                    Text("Nichts zu bestellen").font(.alfaBodyMedium).foregroundStyle(Tok.C.ink)
                }
                .padding(Tok.Space.step16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) { ForEach(lines, id: \.position) { row($0) } }
                        .padding(.horizontal, Tok.Space.step8)
                }
            }
        }
    }

    private func row(_ line: ReorderLine) -> some View {
        HStack(spacing: Tok.Space.step8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("#\(line.position) \(line.name)").font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                Text("Bestand \(StashText.grouped(line.quantity)) · \(ReorderEngine.reasonText(line.reason))")
                    .font(.alfaSmall).foregroundStyle(Tok.C.ink3).lineLimit(1)
            }
            Spacer(minLength: 4)
            Group {
                if !line.link.isEmpty, let url = URL(string: line.link), url.scheme?.lowercased() == "https" {
                    AlfaIconButton(symbol: "arrow.up.right.square", help: "Link öffnen") { NSWorkspace.shared.open(url) }
                } else {
                    Color.clear
                }
            }
            .frame(width: Tok.Space.step28, height: Tok.Space.step28)
            Text(StashText.join(["\(StashText.grouped(line.suggested))", line.unit], separator: " ")).font(.alfaBodyMedium).monospacedDigit().foregroundStyle(Tok.C.ink)
                .lineLimit(1).fixedSize().frame(minWidth: 72, alignment: .trailing)
        }
        .padding(.horizontal, Tok.Space.step8)
        .frame(minHeight: Tok.Space.step40)
        .contentShape(Rectangle())
        .rowBackground(selected: app.selectedPosition == line.position)
        .onTapGesture { app.select(line.position) }
        .accessibilityAddTraits(.isButton)
    }

    private func copy() {
        app.trace("reorder.copy")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ReorderEngine.fileContent(lines), forType: .string)
        app.notify("Nachbestellliste kopiert")
    }

    private func save() {
        app.trace("reorder.save")
        let panel = NSSavePanel()
        panel.title = "Nachbestellliste speichern"
        panel.nameFieldStringValue = "nachbestellung.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ReorderEngine.csv(lines).write(to: url)
            app.notify("Gespeichert: \(url.lastPathComponent)")
        } catch {
            app.fail(error, title: "Speichern fehlgeschlagen")
        }
    }
}
