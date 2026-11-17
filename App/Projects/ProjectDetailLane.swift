import Chrome
import Design
import Project
import QuickLook
import Shell
import SwiftUI

struct ProjectDetailLane: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    @State private var preview: URL?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card))
        Group {
            if let project = projects.selected {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        CardHero(title: project.id, sub: Text(verbatim: subtitle(project)),
                                 mark: String((project.customer.isEmpty ? project.name : project.customer).prefix(1)))
                            .padding(CGFloat(Tokens.Spacing.step16))
                        if projects.contributions.isEmpty {
                            if projects.detailFailed {
                                ContentPlaceholder(kind: .failed, text: appearance.text("projects.detail.failed")) {
                                    Glyph(.alert)
                                } action: {
                                    TextButton(label: appearance.text("projects.retry"), kind: .neutral) { Task { await projects.reload() } }
                                }
                            } else {
                                BlockNote(text: appearance.text("projects.detail.loading"))
                            }
                        }
                        ForEach(projects.contributions) { contribution in
                            switch contribution {
                            case .folder(let folder):
                                FolderContributionCard(projects: projects, contribution: folder, preview: $preview)
                            }
                        }
                    }
                    .padding(.bottom, CGFloat(Tokens.Spacing.step16))
                }
                .scrollIndicators(.never)
                .id(project.id)
            } else {
                ContentPlaceholder(kind: .empty, text: appearance.text("projects.detail.none")) {
                    Glyph(.folder)
                } action: {
                    EmptyView()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(shape.fill(appearance.color(\.lane)))
        .overlay(shape.strokeBorder(appearance.color(\.line), lineWidth: CGFloat(Tokens.Size.hairline)))
        .clipShape(shape)
        .quickLookPreview($preview)
    }

    private func subtitle(_ project: Project) -> String {
        switch (project.customer.isEmpty, project.code.isEmpty) {
        case (false, false): appearance.format("projects.detail.sub", project.customer, project.code)
        case (false, true): project.customer
        case (true, false): project.code
        case (true, true): project.name
        }
    }
}
