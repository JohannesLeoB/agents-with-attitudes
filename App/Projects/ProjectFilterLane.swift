import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectFilterLane: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let folders: FolderConnectorState
    let openSettings: () -> Void
    @State private var creating = false

    var body: some View {
        @Bindable var projects = projects
        VStack(alignment: .leading, spacing: 0) {
            InputField(text: $projects.query, placeholder: appearance.text("projects.search"), labelKey: "projects.search") {
                Glyph(.search).foregroundStyle(appearance.color(\.inkTertiary))
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            ScrollView {
                VStack(spacing: 0) {
                    LaneRow(glyph: .grid, label: appearance.text("projects.year.all"), selected: projects.year == nil,
                            count: Format.number(projects.projects.count)) { projects.year = nil }
                    ForEach(projects.years) { entry in
                        LaneRow(glyph: .clock, label: Text(verbatim: String(entry.year)), selected: projects.year == entry.year,
                                count: Format.number(entry.count)) { projects.year = entry.year }
                    }
                }
                .padding(CGFloat(Tokens.Spacing.step8))
            }
            .scrollIndicators(.never)
            Hairline()
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
                Text(verbatim: count)
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                if folders.connected {
                    TextButton(label: appearance.text("projects.new"), kind: .accent) { creating = true }
                } else {
                    TextButton(label: appearance.text("projects.connect"), kind: .neutral) { openSettings() }
                }
            }
            .padding(CGFloat(Tokens.Spacing.step16))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sheet(isPresented: $creating) {
            ProjectCreateSheet(projects: projects) { creating = false }
        }
    }

    private var count: String {
        let shown = projects.visible.count
        let all = projects.projects.count
        if shown == all { return appearance.format(all == 1 ? "projects.count.one" : "projects.count.other", Format.number(all)) }
        return appearance.format("projects.count.filtered", Format.number(shown), Format.number(all))
    }
}
