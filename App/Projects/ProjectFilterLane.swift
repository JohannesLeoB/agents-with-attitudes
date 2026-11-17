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
    let form: ProjectFormState
    let reveal: () -> Void
    let openSettings: () -> Void
    @State private var chosen: ProjectStart?
    @State private var kinds = AnchorBox()

    private var starts: [ProjectStart] { form.form.starts }

    private var start: ProjectStart? {
        chosen.flatMap { starts.contains($0) ? $0 : nil } ?? starts.first
    }

    var body: some View {
        @Bindable var projects = projects
        let counts = projects.counts
        VStack(alignment: .leading, spacing: 0) {
            InputField(text: $projects.query, placeholder: appearance.text("projects.search"), labelKey: "projects.search") {
                Glyph(.search).foregroundStyle(appearance.color(\.inkTertiary))
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(ProjectCategory.allCases) { category in
                        let count = counts[category] ?? 0
                        LaneRow(glyph: Self.glyph(category), label: appearance.text(category.key), selected: projects.category == category,
                                count: count > 0 ? Format.number(count) : nil) { projects.category = category }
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
                if !folders.connected {
                    TextButton(label: appearance.text("projects.connect"), kind: .neutral) { openSettings() }
                } else if let start {
                    HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                        TextButton(label: appearance.text(start.key), kind: .accent) { begin(start) }
                        if starts.count > 1 {
                            SymbolButton(help: appearance.string("projects.start.choose"), glyph: .chevron, hover: .fill) { chooseStart() }
                                .background(AnchorMarker(box: kinds))
                        }
                    }
                }
            }
            .padding(CGFloat(Tokens.Spacing.step16))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    static func glyph(_ category: ProjectCategory) -> Icon {
        switch category {
        case .active: .folder
        case .favorites: .flag
        case .leads: .personAdd
        case .incomplete: .alert
        case .archived: .archive
        }
    }

    private var count: String {
        let shown = projects.visible.count
        let all = projects.projects.count
        if shown == all { return appearance.format(all == 1 ? "projects.count.one" : "projects.count.other", Format.number(all)) }
        return appearance.format("projects.count.filtered", Format.number(shown), Format.number(all))
    }

    private func begin(_ start: ProjectStart) {
        projects.start(start, parent: start == .supplement ? projects.selected.flatMap { $0.lead ? nil : $0.id } : nil)
        reveal()
    }

    private func chooseStart() {
        let check = appearance.text(SettingsKeys.menuCheck)
        kinds.showMenu(starts.map { item in
            .row(MenuItem(id: item.rawValue, label: appearance.text(item.key), check: item == start ? check : nil) {
                chosen = item
                begin(item)
            })
        })
    }
}
