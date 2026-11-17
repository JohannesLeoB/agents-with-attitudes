import AppKit
import Chrome
import Core
import Design
import Hub
import Mail
import Shell
import Stash
import SwiftUI

struct SettingsCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let id: String
    let depth: Int
    let disconnecting: Bool

    var body: some View {
        let face = SettingsFace(id: id, context: context, readings: context.readings, appearance: appearance)
        CardFace(depth: depth, lacquered: true, last: true, bring: { context.state.open(id) }) { ink in
            CardHeader(front: depth == 0, ink: ink, dot: face.bad ? AlertDot(backdrop: \.lane) : nil) {
                SettingsFaceMark(face: face)
            } title: {
                Text(verbatim: face.title)
                    .designText(size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } meta: {
                Text(verbatim: face.meta)
                    .font(.face(Tokens.TextSize.small))
                    .foregroundStyle(ink)
                    .opacity(CardStackEngine.metaOpacity(depth: depth))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } trailing: {
                CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, fills: false) { context.state.close() }
            }
        } content: {
            ScrollView {
                SettingsDetail(context: context, id: id, disconnecting: disconnecting)
                    .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            }
            .scrollIndicators(.automatic)
            SettingsCardFoot(context: context, id: id)
        }
    }
}

enum SettingsFootCommand: Equatable, Sendable {
    case addTemplate
    case addFolder
    case adoptFolders
    case resetFolders
    case newArea
    case areaFromCassette
    case addContact

    var key: String {
        switch self {
        case .addTemplate: "settings.templates.create"
        case .addFolder: "projects.folder.addTop"
        case .adoptFolders: "projects.folder.adopt"
        case .resetFolders: "projects.folder.reset"
        case .newArea: "stash.area.new"
        case .areaFromCassette: "stash.area.fromKassette"
        case .addContact: "settings.contacts.new"
        }
    }

    var glyph: Icon {
        switch self {
        case .addTemplate, .addFolder, .newArea: .plus
        case .adoptFolders: .folder
        case .resetFolders: .minus
        case .areaFromCassette: .save
        case .addContact: .personAdd
        }
    }

    var labelled: Bool {
        switch self {
        case .addTemplate, .addFolder, .newArea, .addContact: true
        case .adoptFolders, .resetFolders, .areaFromCassette: false
        }
    }
}

struct SettingsCardFoot: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let id: String
    @State private var cassetteURLs: [URL]?

    private var main: [SettingsFootCommand] {
        switch SettingsSection(rawValue: id) {
        case .templates: [.addTemplate]
        case .projectFolder: [.addFolder, .adoptFolders]
        case .datasets: [.newArea, .areaFromCassette]
        case .contacts: [.addContact]
        default: []
        }
    }

    private var tail: [SettingsFootCommand] {
        id == SettingsSection.projectFolder.rawValue ? [.resetFolders] : []
    }

    var body: some View {
        let main = main
        if !main.isEmpty {
            GeometryReader { proxy in
                let plan = CommandBarEngine.plan(main: main.enumerated().map { slot($1, priority: $0) },
                                                 tail: tail.map { CommandSlot(id: $0.key, action: $0, kind: .pill, cost: ShellValues.commandLabelCost) },
                                                 fan: [], fold: [], staticMore: false,
                                                 width: Double(proxy.size.width) - LaneKind.trailing.headLeading - LaneKind.trailing.headTrailing)
                CommandFoot(plan: plan, moreHelp: appearance.string("settings.action.more"), glyph: { $0.glyph }, help: { appearance.string($0.key) },
                            label: { $0.labelled ? appearance.text($0.key) : nil }, perform: { command, _ in perform(command) }, more: { commands, _ in more(commands) }) {
                    resetPill
                }
            }
            .frame(height: Raster.head)
            .sheet(isPresented: Binding(get: { cassetteURLs != nil }, set: { if !$0 { cassetteURLs = nil } })) {
                SourceSetupView(title: appearance.string("stash.area.fromKassette.title"), urls: cassetteURLs ?? [],
                                commit: { context.areas.create(from: $0, table: $1, mapping: $2, name: $3)?.result }) { cassetteURLs = nil }
            }
        }
    }

    private func slot(_ command: SettingsFootCommand, priority: Int) -> CommandSlot<SettingsFootCommand> {
        CommandSlot(id: command.key, action: command, priority: priority,
                    cost: command.labelled ? ShellValues.commandLabelCost : ShellValues.commandIconCost)
    }

    private var resetPill: some View {
        ConfirmPill(
            label: appearance.text("projects.folder.reset"),
            question: appearance.text("projects.folder.reset.question"),
            yes: appearance.text("projects.folder.reset"),
            no: appearance.text("confirm.no"),
            holdHint: appearance.text("projects.folder.reset.hold"),
            showsProgress: false,
            onYes: { FolderConnectorCard.report(context.folders.reset(), state: context.state) }
        )
    }

    private func perform(_ command: SettingsFootCommand) {
        switch command {
        case .addTemplate: TemplatesCard.add(state: context.state)
        case .addFolder:
            FolderConnectorCard.report(context.folders.add(under: nil, name: appearance.string("projects.folder.newName")), state: context.state)
        case .adoptFolders: FolderConnectorCard.adopt(folders: context.folders, state: context.state)
        case .resetFolders: break
        case .newArea: context.areas.create(title: context.areas.freeTitle(appearance.string("stash.area.newTitle")))
        case .areaFromCassette:
            cassetteURLs = SourceSetupView.pick(folder: EarthFolderStore.cassettes, title: appearance.string("stash.area.fromKassette.title"))
        case .addContact: context.inbox.contacts.add()
        }
    }

    private func more(_ commands: [SettingsFootCommand]) -> [MenuEntry] {
        commands.map { command in
            .row(MenuItem(id: command.key, label: appearance.text(command.key)) { perform(command) })
        }
    }
}
