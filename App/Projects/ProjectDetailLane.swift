import AppKit
import Chrome
import Design
import Project
import QuickLook
import Shell
import SwiftUI

struct ProjectDetailLane: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let form: ProjectFormState
    let desk: DeskState
    @State private var preview: URL?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card))
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ProjectCommandHead(projects: projects, form: form, desk: desk, width: Double(proxy.size.width))
                Group {
                    if let start = projects.creating {
                        ScrollView {
                            ProjectCreateCard(projects: projects, start: start)
                                .padding(.bottom, CGFloat(Tokens.Spacing.step16))
                        }
                        .scrollIndicators(.never)
                        .id(start)
                    } else if let project = projects.selected {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                ProjectFactsCard(projects: projects, form: form, project: project)
                                contributions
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
            }
        }
        .quickLookPreview($preview)
    }

    private var showsTree: Bool {
        form.form.sections.contains { section in section.fields.contains { $0.on && $0.builtin == .folders } }
    }

    @ViewBuilder
    private var contributions: some View {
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
                FolderContributionCard(projects: projects, contribution: folder, showsTree: showsTree, preview: $preview)
            }
        }
    }
}

enum ProjectCommand: Equatable, Sendable {
    case favorite
    case folder
    case promote
    case supplement
    case archive
    case unarchive
    case fold
}

struct ProjectCommandHead: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let form: ProjectFormState
    let desk: DeskState
    let width: Double

    private var project: Project? { projects.creating == nil ? projects.selected : nil }

    private var folder: URL? {
        projects.contributions.lazy.compactMap { contribution -> URL? in
            switch contribution {
            case .folder(let folder): folder.root.url
            }
        }.first
    }

    var body: some View {
        var main: [CommandSlot<ProjectCommand>] = []
        if let project {
            let facts = project.facts
            main.append(CommandSlot(id: "favorite", action: .favorite, accent: facts.favorite))
            main.append(CommandSlot(id: "folder", action: .folder, priority: 1, off: folder == nil))
            if facts.lead && !facts.archived {
                main.append(CommandSlot(id: "promote", action: .promote, kind: .pill, cost: ShellValues.commandLabelCost))
            }
            if !facts.lead && !facts.archived && form.form.starts.contains(.supplement) {
                main.append(CommandSlot(id: "supplement", action: .supplement, priority: 2))
            }
            main.append(CommandSlot(id: "archive", action: facts.archived ? .unarchive : .archive, priority: 1))
        }
        let open = desk.widths.all.filter { $0 > desk.measure.laneFolded }.count
        let fold = open > 1 ? [CommandSlot<ProjectCommand>(id: "fold", action: .fold)] : []
        let plan = CommandBarEngine.plan(main: main, tail: [], fan: [], fold: fold, staticMore: false, width: width - LaneKind.trailing.headLeading - LaneKind.trailing.headTrailing)
        return CommandHead(plan: plan, moreHelp: appearance.string("projects.action.more"), glyph: glyph, help: help, perform: perform,
                           more: more) {
            TextButton(label: appearance.text("projects.action.promote"), kind: .neutral) { perform(.promote) } glyph: {
                Glyph(.personAdd)
            }
        }
    }

    private func glyph(_ command: ProjectCommand) -> Icon? {
        switch command {
        case .favorite: .flag
        case .folder: .folder
        case .promote: .personAdd
        case .supplement: .compose
        case .archive, .unarchive: .archive
        case .fold: .minus
        }
    }

    private func help(_ command: ProjectCommand) -> String {
        switch command {
        case .favorite: appearance.string(project?.facts.favorite == true ? "projects.action.unfavorite" : "projects.action.favorite")
        case .folder: appearance.string("projects.action.folder")
        case .promote: appearance.string("projects.action.promote")
        case .supplement: appearance.string("projects.action.supplement")
        case .archive: appearance.string("projects.action.archive")
        case .unarchive: appearance.string("projects.action.unarchive")
        case .fold: appearance.string("projects.action.fold")
        }
    }

    private func perform(_ command: ProjectCommand) {
        guard let project else {
            if command == .fold { desk.toggleFold(.trailing) }
            return
        }
        let id = project.id
        switch command {
        case .favorite: Task { await projects.change(id) { $0.favorite.toggle() } }
        case .folder: if let folder { NSWorkspace.shared.open(folder) }
        case .promote: Task { await projects.promote(id) }
        case .supplement: projects.start(.supplement, parent: id)
        case .archive: Task { await projects.archive(id) }
        case .unarchive: Task { await projects.change(id) { $0.archived = false } }
        case .fold: desk.toggleFold(.trailing)
        }
    }

    private func more(_ commands: [ProjectCommand]) -> [MenuEntry] {
        commands.enumerated().map { index, command in
            .row(MenuItem(id: String(index), label: Text(verbatim: help(command))) { perform(command) })
        }
    }
}
