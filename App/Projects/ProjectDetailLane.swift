import AppKit
import Chrome
import Core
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
    let cartLine: CartLineResolver
    let links: ProjectLinks
    @State private var preview: URL?

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ProjectCommandHead(projects: projects, form: form, desk: desk, width: Double(proxy.size.width))
                if projects.open.isEmpty {
                    ContentPlaceholder(kind: .empty, text: appearance.text("projects.detail.none"))
                } else {
                    CardStack(order: projects.open, overviewOpen: projects.overview) { card, depth in
                        ProjectStackCard(projects: projects, form: form, cartLine: cartLine, links: links, card: card, depth: depth,
                                         preview: $preview)
                    } overview: {
                        overview
                    }
                }
            }
        }
        .quickLookPreview($preview)
    }

    private var overview: some View {
        let entries = projects.open.reversed().compactMap(entry)
        return OverviewGrid(entries: entries, size: .medium, hot: projects.overviewHot, aim: { projects.overviewHot = $0 })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(appearance.color(\.lane))
    }

    private func entry(_ card: ProjectCard) -> OverviewEntry? {
        let choose = {
            projects.bring(card)
            projects.overview = false
        }
        switch card {
        case .create:
            guard let start = projects.creating else { return nil }
            return OverviewEntry(id: card.id, mark: .icon(ProjectDeck.glyph(start)), headline: appearance.text(start.key), meta: Text(verbatim: ""),
                                 highlighted: false, body: "", preview: "", current: projects.front == card,
                                 close: { projects.close(card) }, choose: choose)
        case .project(let id):
            guard let project = projects.project(id) else { return nil }
            return ProjectText.entry(project, projects: projects, appearance: appearance, current: projects.front == card,
                                     close: { projects.close(card) }, choose: choose)
        }
    }
}

struct ProjectStackCard: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let form: ProjectFormState
    let cartLine: CartLineResolver
    let links: ProjectLinks
    let card: ProjectCard
    let depth: Int
    @Binding var preview: URL?

    private var project: Project? {
        if case .project(let id) = card { return projects.project(id) }
        return nil
    }

    var body: some View {
        CardFace(depth: depth, lacquered: true, last: depth == projects.open.count - 1, bring: { projects.bring(card) }) { ink in
            head(ink)
        } content: {
            content
        }
    }

    private func head(_ ink: Color) -> some View {
        CardHeader(front: depth == 0, ink: ink, depth: depth) {
            if let project {
                Text(verbatim: Initials.from(project.title))
            } else {
                Glyph(ProjectDeck.glyph(projects.creating ?? .project))
            }
        } title: {
            title
                .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        } meta: {
            Text(verbatim: meta)
        } trailing: {
            if let project, !projects.pinned.contains(project.id) {
                CardHeadButton(help: appearance.string("card.pin"), glyph: .pin, ink: ink) { projects.pin(project.id) }
            }
            CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, fills: false) { projects.close(card) }
        }
    }

    private var title: Text {
        if let project { return Text(verbatim: project.title) }
        return appearance.text((projects.creating ?? .project).key)
    }

    private var meta: String {
        guard let project else { return "" }
        if depth > 0 { return ProjectText.day(project.modified, locale: appearance.locale) }
        return Format.join([ProjectText.label(project, appearance: appearance), ProjectText.subject(project)])
    }

    @ViewBuilder
    private var content: some View {
        switch card {
        case .create:
            if let start = projects.creating {
                ProjectCreateCard(projects: projects, start: start)
                    .id(start)
            }
        case .project:
            if let project {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ProjectFactsCard(projects: projects, form: form, project: project, cartLine: cartLine)
                        if shows(.tasks) { ProjectTasksBlock(tasks: links.tasks, project: project, connect: { links.connect(.tasks) }) }
                        if shows(.time) { ProjectTimeBlock(time: links.time, project: project, connect: { links.connect(.time) }) }
                        if shows(.mail) || shows(.dates) {
                            ProjectMessagesBlock(messages: links.messages, project: project, showsMail: shows(.mail), showsDates: shows(.dates),
                                                 openMail: links.openMail, connectMail: { links.connect(.mail) },
                                                 connectCalendar: { links.connect(.calendar) })
                        }
                        contributions
                    }
                    .padding(.bottom, Raster.listInset)
                }
                .scrollIndicators(.never)
                .id(project.id)
            }
        }
    }

    private func shows(_ field: ProjectBuiltinField) -> Bool {
        form.form.sections.contains { section in section.fields.contains { $0.on && $0.builtin == field } }
    }

    @ViewBuilder
    private var contributions: some View {
        if projects.contributions.isEmpty {
            if projects.detailFailed {
                ContentPlaceholder(kind: .failed, text: appearance.text("projects.detail.failed")) {
                    Glyph(.alert)
                } action: {
                    TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { Task { await projects.reload() } }
                }
            } else {
                ContentPlaceholder(loading: appearance.text("projects.detail.loading"))
            }
        }
        ForEach(projects.contributions) { contribution in
            switch contribution {
            case .folder(let folder):
                FolderContributionCard(projects: projects, contribution: folder, showsTree: shows(.folders), preview: $preview)
            }
        }
    }
}

enum ProjectCommand: Equatable, Sendable {
    case favorite
    case folder
    case edit
    case promote
    case supplement
    case archive
    case unarchive
    case overview
    case backToStack
    case fold
}

struct ProjectCommandHead: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let form: ProjectFormState
    let desk: DeskState
    let width: Double

    private var project: Project? {
        guard !projects.overview, case .project(let id) = projects.front else { return nil }
        return projects.project(id)
    }

    var body: some View {
        var main: [CommandSlot<ProjectCommand>] = []
        if let project {
            let facts = project.facts
            main.append(CommandSlot(id: "favorite", action: .favorite, accent: facts.favorite))
            main.append(CommandSlot(id: "folder", action: .folder, priority: 1))
            main.append(CommandSlot(id: "edit", action: .edit, priority: 1, off: !project.factsLoaded, accent: projects.editing))
            main.append(CommandSlot(id: "archive", action: facts.archived ? .unarchive : .archive, priority: 1))
            if facts.lead && !facts.archived {
                main.append(CommandSlot(id: "promote", action: .promote, kind: .pill, cost: Tokens.Size.commandLabelWidth, off: projects.promoting))
            }
            if !facts.lead && !facts.archived && form.form.starts.contains(.supplement) {
                main.append(CommandSlot(id: "supplement", action: .supplement, priority: 2))
            }
        }
        let fan = !projects.open.isEmpty || projects.overview
            ? [CommandSlot<ProjectCommand>(id: "overview", action: projects.overview ? .backToStack : .overview)] : []
        let fold = desk.canFold ? [CommandSlot<ProjectCommand>(id: "fold", action: .fold)] : []
        let plan = CommandBarEngine.plan(main: main, tail: [], fan: fan, fold: fold, staticMore: false,
                                         width: Raster.commandRoom(width))
        return CommandHead(plan: plan, moreHelp: appearance.string("chrome.lane.more"), glyph: glyph, help: help, perform: perform,
                           more: more) {
            TextButton(label: appearance.text("projects.action.promote"), kind: .neutral, disabled: projects.promoting) { perform(.promote) } glyph: {
                Glyph(.personAdd)
            }
        }
    }

    private func glyph(_ command: ProjectCommand) -> Icon? {
        switch command {
        case .favorite: .flag
        case .folder: .folder
        case .edit: .compose
        case .promote: .personAdd
        case .supplement: .plus
        case .archive, .unarchive: .archive
        case .overview: .grid
        case .backToStack: .close
        case .fold: .minus
        }
    }

    private func help(_ command: ProjectCommand) -> String {
        switch command {
        case .favorite: appearance.string(project?.facts.favorite == true ? "projects.action.unfavorite" : "projects.action.favorite")
        case .folder: appearance.string("projects.action.folder")
        case .edit: appearance.string(projects.editing ? "projects.action.editDone" : "projects.action.edit")
        case .promote: appearance.string("projects.action.promote")
        case .supplement: appearance.string("projects.action.supplement")
        case .archive: appearance.string("projects.action.archive")
        case .unarchive: appearance.string("projects.action.unarchive")
        case .overview: appearance.string("projects.action.overview")
        case .backToStack: appearance.string("projects.action.backToStack")
        case .fold: appearance.format("chrome.lane.fold.named", appearance.string("area.projects.lane.trailing"))
        }
    }

    private func perform(_ command: ProjectCommand) {
        switch command {
        case .overview:
            projects.overview = true
            return
        case .backToStack:
            projects.overview = false
            return
        case .fold:
            desk.toggleFold(.trailing)
            return
        default:
            break
        }
        guard let project else { return }
        let id = project.id
        switch command {
        case .favorite: ProjectActions.toggleFavorite(id, projects: projects)
        case .folder: ProjectActions.openFolder(id, projects: projects)
        case .edit: projects.editing.toggle()
        case .promote: Task { await projects.promote(id) }
        case .supplement: projects.start(.supplement, parent: id)
        case .archive: Task { await projects.archive(id) }
        case .unarchive: Task { await projects.change(id) { $0.archived = false } }
        case .overview, .backToStack, .fold: break
        }
    }

    private func more(_ commands: [ProjectCommand]) -> [MenuEntry] {
        commands.enumerated().map { index, command in
            .row(MenuItem(id: String(index), label: Text(verbatim: help(command))) { perform(command) })
        }
    }
}
