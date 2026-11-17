import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

struct EditorLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let folders: FolderConnectorState
    let desk: DeskState
    @State private var anchor = AnchorBox()
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            VStack(spacing: CGFloat(Tokens.Spacing.step2)) {
                ForEach(EditorKind.allCases) { kind in
                    LaneRow(glyph: DrawsIcon.editor(kind), label: appearance.text(kind.key), selected: draws.editor == kind,
                            count: Format.number(kind.layers.count)) {
                        draws.editor = kind
                    }
                }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .padding(.top, CGFloat(Tokens.Spacing.step4))
            .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            Hairline().padding(.horizontal, CGFloat(Tokens.Spacing.step20))
            SectionMark(label: appearance.text("draws.editions"), detail: Text(verbatim: Format.number(draws.editions.count)))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
            Spacer(minLength: 0)
            EditionDeck(draws: draws)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { folders.reconnect() }
        .task(id: folders.connected) { await draws.projects.reload() }
    }

    private var head: some View {
        let title = DrawsText.project(draws, appearance)
        let letter = draws.current?.letter ?? ""
        return LaneHead(lane: .leading) {
            Button(action: chooseProject) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: title)
                        .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(verbatim: appearance.format("draws.subtitle", letter))
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        .lineLimit(1)
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .frame(height: CGFloat(Tokens.Spacing.step36))
                .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(hovering ? appearance.color(\.hover) : Color.clear))
                .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
            }
            .buttonStyle(.plain)
            .padding(.leading, -CGFloat(Tokens.Spacing.step8))
            .background(AnchorMarker(box: anchor))
            .onHover { hovering = $0 }
            .help(appearance.text("draws.project.choose"))
            .accessibilityLabel(appearance.text("draws.project.choose"))
            .accessibilityValue(Text(verbatim: title))
            .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
            Spacer(minLength: 0)
            DrawsHeadTools(desk: desk, lane: .leading, name: appearance.string("app.draws"))
        }
    }

    private func chooseProject() {
        let check = appearance.text(SettingsKeys.menuCheck)
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "none", label: appearance.text("draws.project.without"), check: draws.projectID == nil ? check : nil) {
                draws.choose(project: nil)
            }),
        ]
        let active = ProjectListEngine.filter(draws.projects.projects, query: "", category: .active)
        if !active.isEmpty { entries.append(.separator(id: "projects")) }
        entries += active.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: project.number.isEmpty ? nil : Text(verbatim: project.number),
                          check: draws.projectID == project.id ? check : nil) {
                draws.choose(project: project.id)
            })
        }
        anchor.showMenu(entries)
    }
}
