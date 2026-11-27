import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import Stash
import SwiftUI

enum SettingsCommand: Equatable, Sendable {
    case connect
    case disconnect
    case check
    case renew
    case resetUsage
    case clearCache
    case addTemplate
    case addFolder
    case adoptFolders
    case clearFolders
    case addContact
    case newDataset
    case datasetFromAirtable
    case datasetFromSource
    case datasetFromFolder
    case removeArea
    case export
    case signOut
    case retire
    case copyDiagnosis
    case revealPack
    case addSignature
    case removeSignature
    case toConnection
    case chooseRoot
    case forgetRoot
    case chooseEarth
    case revealEarth
    case revealFlows
    case revealSource
    case resetForm
    case openDataset
    case removeDataset
    case fold
    case switchOff

    var asks: Bool {
        [.disconnect, .forgetRoot, .resetUsage, .resetForm, .removeArea, .removeDataset, .signOut, .retire, .switchOff].contains(self)
    }

    var signal: Bool { [.disconnect, .forgetRoot, .removeArea, .removeDataset, .retire, .switchOff].contains(self) }

    var disconnects: Bool { self == .disconnect || self == .forgetRoot }

    var glyph: Icon {
        switch self {
        case .connect: .link
        case .disconnect: .unlink
        case .check: .tick
        case .renew: .link
        case .resetUsage, .clearCache: .minus
        case .addTemplate, .addFolder, .newDataset: .plus
        case .adoptFolders, .datasetFromFolder: .folder
        case .clearFolders, .fold: .minus
        case .addContact: .personAdd
        case .datasetFromAirtable: .plug
        case .datasetFromSource: .docText
        case .removeArea, .retire: .trash
        case .export: .export
        case .signOut: .unlink
        case .copyDiagnosis: .doc
        case .revealPack: .folder
        case .addSignature: .compose
        case .removeSignature: .minus
        case .toConnection: .plug
        case .chooseRoot: .folder
        case .forgetRoot: .unlink
        case .chooseEarth: .folder
        case .revealEarth: .eye
        case .revealFlows, .revealSource: .folder
        case .resetForm: .minus
        case .openDataset: .forward
        case .removeDataset: .trash
        case .switchOff: .unlink
        }
    }

    var key: String {
        switch self {
        case .connect: "settings.action.connect"
        case .disconnect: "settings.action.disconnect"
        case .check: "settings.action.check"
        case .renew: "common.reconnect"
        case .resetUsage: "settings.usage.reset"
        case .clearCache: "settings.action.clearCache"
        case .addTemplate: "settings.templates.create"
        case .addFolder: "projects.folder.addTop"
        case .adoptFolders: "projects.folder.adopt"
        case .clearFolders: "projects.folder.clear"
        case .addContact: "settings.contacts.new"
        case .newDataset: "settings.datasets.add"
        case .datasetFromAirtable: "settings.datasets.fromAirtable"
        case .datasetFromSource: "stash.dataset.fromSource"
        case .datasetFromFolder: "stash.dataset.fromFolder"
        case .removeArea: "stash.area.remove"
        case .export: "settings.account.export"
        case .signOut: "settings.identity.signOut.action"
        case .retire: "settings.identity.retire.action"
        case .copyDiagnosis: "settings.system.copyDiagnosis"
        case .revealPack: "settings.finder"
        case .addSignature: "settings.signature.create"
        case .removeSignature: "settings.signature.remove"
        case .toConnection: "settings.mailbox.connection"
        case .chooseRoot: "settings.projectFolder.choose"
        case .forgetRoot: "settings.projectFolder.forget"
        case .chooseEarth: "settings.projectFolder.choose"
        case .revealEarth: "settings.finder"
        case .revealFlows, .revealSource: "settings.finder"
        case .resetForm: "settings.form.reset"
        case .openDataset: "settings.dataset.open"
        case .removeDataset: "settings.datasets.removeRow"
        case .fold: "chrome.lane.fold"
        case .switchOff: "settings.socket.switchOff"
        }
    }
}

struct SupplyOff: Equatable {
    let connector: Connector.ID
    let capability: Capability
}

enum SettingsSheet: Identifiable {
    case airtable(String)
    case source(String, [URL])

    var id: String {
        switch self {
        case .airtable(let area): "airtable." + area
        case .source(let area, _): "source." + area
        }
    }
}

struct SettingsCommandHead: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let readings: [ConnectorReading]
    let width: Double
    @Binding var asking: SettingsCommand?
    @Binding var sheet: SettingsSheet?

    private var state: SettingsState { context.state }

    private var entry: SettingsEntry? { context.entry }

    private var reading: ConnectorReading? {
        guard case .service(let id) = entry else { return nil }
        return readings.first { $0.info.id == id }
    }

    private var mailAccount: Connector? {
        guard case .mailAccount(let id) = entry else { return nil }
        return context.mailAccounts(readings).first { $0.id == id }
    }

    private var area: String? {
        guard case .area(let id) = entry else { return nil }
        return id
    }

    private var commands: [SettingsCommand] {
        switch entry {
        case .service:
            guard let reading, !reading.info.listsAccounts else { return [] }
            switch reading.state {
            case .notConnected: return [.connect]
            case .connecting: return []
            case .connected, .working, .failed, .unreadable: return [.check, .renew, .disconnect]
            }
        case .mailAccount: return mailAccount == nil ? [] : [.check, .renew, .disconnect]
        case .section(.account): return (context.account.exporter.canRun ? [.export] : []) + [.signOut]
        case .section(.about): return [.copyDiagnosis]
        case .section(.places): return [.check, .chooseEarth, .revealEarth]
        case .section(.dataFlows): return [.revealFlows]
        case .pack: return [.revealPack]
        case .mailbox(let id): return [context.state.signature(id) == nil ? .addSignature : .removeSignature]
        case .section(.templates): return [.addTemplate]
        case .section(.projectFolder): return context.folders.linkState == .notConnected ? [.chooseRoot] : [.check, .chooseRoot, .forgetRoot]
        case .section(.folderScheme): return [.addFolder, .adoptFolders]
        case .dataset(let area, let id):
            guard let shelf = context.areas.shelves[area] else { return [] }
            let link: [SettingsCommand] = switch shelf.link(of: id)?.kind {
            case nil: []
            case FolderSourceStore.kind?: [.check]
            default: [.check, .renew, .disconnect]
            }
            return [.openDataset] + link + (shelf.sourceFolder(of: id) == nil ? [] : [.revealSource])
        case .section(.contacts): return [.addContact]
        case .area(let id):
            let make: [SettingsCommand] = context.areas.shelves[id] == nil ? []
                : [.newDataset, .datasetFromAirtable, .datasetFromSource, .datasetFromFolder]
            return make + (context.areas.removable(id) ? [.removeArea] : [])
        default: return []
        }
    }

    private var moreOnly: [SettingsCommand] {
        guard asking == nil else { return [] }
        switch entry {
        case .section(.account): return [.retire]
        case .service:
            guard let reading, reading.state != .notConnected else { return [] }
            let usage: [SettingsCommand] = reading.info.id == ClaudeCredential.provider ? [.resetUsage] : []
            let cache: [SettingsCommand] = reading.info.extras.contains(.clear) ? [.clearCache] : []
            return usage + cache
        case .mailbox(let id): return context.mailbox(id, readings).flatMap(context.connection) == nil ? [] : [.toConnection]
        case .section(.folderScheme): return context.folders.scheme == .empty ? [] : [.clearFolders]
        case .section(.formStarts), .section(.formPhases), .section(.formKinds), .section(.formComplete), .form: return context.form.custom ? [.resetForm] : []
        case .dataset(let area, let id):
            guard let shelf = context.areas.shelves[area] else { return [] }
            return shelf.space.first.id == id ? [] : [.removeDataset]
        default: return []
        }
    }

    var body: some View {
        let main = asking == nil
            ? commands.enumerated().map { index, command in
                CommandSlot(id: command.key, action: command, priority: index,
                            off: (command == .export && context.account.exporter.running)
                                || ([.check, .renew, .disconnect].contains(command) && context.flow.busy),
                            signal: command.signal)
            }
            : []
        let tail = asking.map { [CommandSlot<SettingsCommand>(id: "pill", action: $0, kind: .pill, cost: Tokens.Size.commandConfirmWidth)] } ?? []
        let fold = context.desk.canFold && asking == nil ? [CommandSlot<SettingsCommand>(id: "fold", action: .fold)] : []
        let plan = CommandBarEngine.plan(main: main, tail: tail, fan: [], fold: fold, staticMore: !moreOnly.isEmpty,
                                         width: Raster.commandRoom(width))
        return CommandHead(plan: plan, moreHelp: appearance.string("chrome.lane.more"), glyph: \.glyph, help: help, perform: perform,
                           more: more) {
            pill
        }
    }

    @ViewBuilder
    private var pill: some View {
        switch asking {
        case .disconnect:
            if let reading {
                disconnectPill(reading)
            } else if let mailAccount {
                confirm(.disconnect, question: Text(verbatim: MailAccountCard.question(mailAccount, appearance: appearance)),
                        hold: appearance.text("settings.hold.remove")) {
                    guard !context.flow.busy else { return state.notify("settings.flow.busy") }
                    context.flow.claim(SettingsEntry.mailAccount(mailAccount.id).id)
                    Task { await context.flow.remove([mailAccount.id]) }
                }
            } else if case .dataset(let area, let id) = entry, let shelf = context.areas.shelves[area], let link = shelf.link(of: id) {
                confirm(.disconnect, question: Text(verbatim: appearance.format("settings.disconnect.ask", link.title(appearance)))) {
                    do { try shelf.unlink(id) } catch { context.fail(error, appearance) }
                }
            }
        case .switchOff:
            if let off = context.ask.off, let connector = context.setup.connectors.first(where: { $0.id == off.connector }) {
                confirm(.switchOff, question: Text(verbatim: appearance.format("settings.socket.offAsk", appearance.string(off.capability.key)))) {
                    context.setup.setCapabilities(connector.id, connector.capabilities.subtracting([off.capability]))
                }
            }
        case .forgetRoot:
            confirm(.forgetRoot, question: Text(verbatim: appearance.format("settings.disconnect.ask",
                                                                           context.folders.root?.lastPathComponent
                                                                               ?? appearance.string("settings.section.projectFolder")))) {
                ProjectFolderCard.forget(folders: context.folders, state: state)
            }
        case .resetUsage:
            confirm(.resetUsage, question: appearance.text("settings.usage.reset.ask")) {
                context.usage.reset()
            }
        case .resetForm:
            confirm(.resetForm, question: appearance.text("settings.form.reset.question")) {
                context.form.reset()
            }
        case .removeDataset:
            if case .dataset(let area, let id) = entry, let shelf = context.areas.shelves[area],
               let dataset = shelf.datasets.first(where: { $0.id == id }) {
                confirm(.removeDataset, question: appearance.text(dataset.isFolder ? "settings.datasets.remove.folderQuestion"
                                                                    : "settings.datasets.remove.question")) {
                    do { try shelf.remove(id) } catch { context.fail(error, appearance) }
                }
            }
        case .removeArea:
            if let area {
                confirm(.removeArea, question: appearance.text("stash.area.remove.question")) {
                    do { try context.areas.remove(area) } catch { context.fail(error, appearance) }
                    state.select(.areas, showing: context.areas.ids.first.map { SettingsEntry.area($0).id })
                }
            }
        case .signOut:
            confirm(.signOut, question: appearance.text("settings.signOut.question")) {
                context.account.signOut(retiring: false, context: context)
            }
        case .retire:
            confirm(.retire, question: appearance.text("settings.retire.question")) {
                context.account.signOut(retiring: true, context: context)
            }
        default: EmptyView()
        }
    }

    private func confirm(_ command: SettingsCommand, question: Text, hold: Text? = nil, onYes: @escaping () -> Void) -> some View {
        let label = appearance.string(command.key)
        return ConfirmPill(question: question, yes: Text(verbatim: label),
                           holdHint: hold ?? Text(verbatim: appearance.format("common.holdTo", label)), startsAsking: true, showsProgress: false,
                           onYes: {
                               asking = nil
                               onYes()
                           }, onNo: { asking = nil }) {
            Glyph(command.glyph)
        }
    }

    private func disconnectPill(_ reading: ConnectorReading) -> some View {
        let target = reading.leadAddress ?? appearance.string(reading.info.nameKey)
        return confirm(.disconnect, question: Text(verbatim: appearance.format("settings.disconnect.ask", target))) {
            guard !context.flow.busy else { return state.notify("settings.flow.busy") }
            let removed = reading.removedOnDisconnect
            context.flow.claim(reading.info.id)
            Task { await context.flow.remove(removed) }
        }
    }

    private func help(_ command: SettingsCommand) -> String {
        guard command != .fold else { return appearance.format("chrome.lane.fold.named", appearance.string("area.settings.lane.trailing")) }
        return appearance.string(command.key)
    }

    private func perform(_ command: SettingsCommand) {
        if command.asks {
            asking = command
            return
        }
        switch command {
        case .connect: if let reading { context.perform(reading.step, for: reading.info.id) }
        case .check: check()
        case .renew:
            if let mailAccount {
                context.perform(.renew(mailAccount.id), for: SettingsEntry.mailAccount(mailAccount.id).id)
            } else if let reading {
                context.perform(reading.step, for: reading.info.id)
            } else if case .dataset(let area, let id) = entry, let link = context.areas.shelves[area]?.link(of: id) {
                context.perform(.renew(link.connector), for: link.kind)
                state.show(.service(link.kind))
            }
        case .clearCache:
            Task { [context, state] in
                await context.clearCache()
                state.notify("settings.toast.cacheCleared")
            }
        case .addTemplate: TemplatesCard.add(state: state)
        case .addFolder:
            FolderSchemeCard.run(state: state, appearance: appearance) {
                try context.folders.add(under: nil, name: appearance.string("projects.folder.newName"))
            }
        case .adoptFolders: FolderSchemeCard.adopt(folders: context.folders, state: state, appearance: appearance)
        case .clearFolders: FolderSchemeCard.clear(folders: context.folders, state: state, appearance: appearance)
        case .chooseRoot: ProjectFolderCard.choose(folders: context.folders, state: state)
        case .chooseEarth: context.earth.choose(state: state)
        case .revealEarth: context.earth.reveal()
        case .revealFlows: context.flows.reveal()
        case .revealSource:
            if case .dataset(let area, let id) = entry, let folder = context.areas.shelves[area]?.sourceFolder(of: id) {
                NSWorkspace.shared.activateFileViewerSelecting([folder])
            }
        case .openDataset:
            if case .dataset(let area, let id) = entry, let shelf = context.areas.shelves[area] {
                shelf.choose(id)
                context.desk.select(area)
            }
        case .addContact:
            if let failure = context.inbox.contacts.add() { context.state.notify(failure.key, failed: true) }
        case .newDataset:
            if let area, let shelf = context.areas.shelves[area] {
                do {
                    let dataset = try shelf.create(name: shelf.freeName(appearance.string("stash.dataset.defaultName")))
                    state.show(.dataset(area: area, dataset: dataset.id))
                } catch { context.fail(error, appearance) }
            }
        case .datasetFromAirtable: if let area { sheet = .airtable(area) }
        case .datasetFromSource: if let area, let urls = SourceSetupView.pick(title: appearance.string("stash.source.newTitle"), message: appearance.string("stash.source.pickMessage")) { sheet = .source(area, urls) }
        case .datasetFromFolder:
            if let area, let shelf = context.areas.shelves[area], let url = MediaFolderPicker.pick(appearance) {
                do { try shelf.connect(folder: url) } catch { context.fail(error, appearance) }
            }
        case .export: context.account.export(state: state)
        case .copyDiagnosis: AboutCard.copyDiagnosis(state: state, appearance: appearance)
        case .revealPack:
            if case .pack(let id) = entry, let pack = context.packs.first(where: { $0.id == id }) { PackCard.reveal(pack) }
        case .addSignature: if case .mailbox(let id) = entry { state.setSignature("", for: id) }
        case .removeSignature: if case .mailbox(let id) = entry { state.removeSignature(for: id) }
        case .toConnection:
            if case .mailbox(let id) = entry, let target = context.mailbox(id, readings).flatMap(context.connection) { state.show(target) }
        case .fold: context.desk.toggleFold(.trailing)
        case .disconnect, .forgetRoot, .resetUsage, .resetForm, .removeArea, .removeDataset, .signOut, .retire, .switchOff: break
        }
    }

    private func check() {
        switch entry {
        case .mailAccount:
            guard let mailAccount else { return }
            guard !context.flow.busy else { return state.notify("settings.flow.busy") }
            context.flow.claim(SettingsEntry.mailAccount(mailAccount.id).id)
            Task { await context.flow.probe(mailAccount.id) }
        case .service:
            guard let reading, let lead = reading.lead else { return }
            guard !context.flow.busy else { return state.notify("settings.flow.busy") }
            context.flow.claim(reading.info.id)
            Task { await context.flow.probe(lead.id) }
        case .section(.places): context.earth.check(state: state)
        case .section(.projectFolder): ProjectFolderCard.check(folders: context.folders, state: state)
        case .dataset(let area, let id):
            guard let shelf = context.areas.shelves[area] else { return }
            guard shelf.status[id]?.isPulling != true else { return state.notify("stash.sync.pulling") }
            Task { [state, appearance] in
                if let failure = await shelf.check(id) { state.fail(appearance.say(Phrase(failure))) } else { state.notify("settings.check.ok.title") }
            }
        default: break
        }
    }

    private func more(_ commands: [SettingsCommand]) -> [MenuEntry] {
        (commands + moreOnly).map { command in
            .row(MenuItem(id: command.key, label: Text(verbatim: help(command)), danger: command.signal) { perform(command) })
        }
    }
}

extension ConnectorReading {
    var removedOnDisconnect: [Connector.ID] {
        leadAddress != nil ? lead.map { [$0.id] } ?? [] : connectors.map(\.id)
    }
}

struct SettingsStack: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    @State private var sheet: SettingsSheet?

    private var state: SettingsState { context.state }

    private var asking: SettingsCommand? { context.ask.command }

    var body: some View {
        let readings = context.readings
        let ask = context.ask
        GeometryReader { proxy in
            VStack(spacing: 0) {
                SettingsCommandHead(context: context, readings: readings, width: proxy.size.width,
                                    asking: Binding(get: { ask.command }, set: { ask.command = $0 }), sheet: $sheet)
                if state.front == nil {
                    ContentPlaceholder(kind: .empty, text: appearance.text("settings.detail.none"))
                } else {
                    CardStack(order: state.front.map { [$0] } ?? [], overviewOpen: false) { id, depth in
                        SettingsCard(context: context, id: id, depth: depth, disconnecting: asking?.disconnects == true && state.front == id)
                    } overview: {
                        EmptyView()
                    }
                    .environment(\.narrowCard, proxy.size.width < Tokens.Size.breakpointNarrowCard)
                }
            }
        }
        .onChange(of: state.front) { context.ask.command = nil }
        .onChange(of: context.landing, initial: true) { _, landing in
            if let landing { state.show(landing) }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .airtable(let area):
                if let shelf = context.areas.shelves[area] {
                    AirtablePickSheet(shelf: shelf, ports: AirtablePickSheet.ports(shelf), openConnections: {
                        self.sheet = nil
                        state.show(.service(AirtableDatasetAdapter.kind))
                    }) { self.sheet = nil }
                }
            case .source(let area, let urls):
                if let shelf = context.areas.shelves[area] {
                    SourceSetupView(shelf: shelf, urls: urls, title: appearance.string("stash.source.newTitle")) { self.sheet = nil }
                }
            }
        }
    }
}
