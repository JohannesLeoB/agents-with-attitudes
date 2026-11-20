import Airtable
import Assistant
import Core
import Foundation
import Google
import Hub
import Mail
import Project
import Sevdesk
import Shell
import Stash
import Storage

@MainActor
struct PartsWorld {
    let sample: WorldSample
    let session: AppSession
    let folder: URL
    let suite: String
    let drafts: [UUID]

    static let defaultsFile = "defaults"

    var inbox: InboxState { session.inbox }

    var settingsContext: SettingsContext? { (session.panes["settings"] as? SettingsPane)?.context }

    static func build(_ sample: WorldSample, in parent: URL, provider: (any ConversationPort)? = nil, http: URLSession = .shared,
                      attention: any AttentionPort = AttentionClient(), stash: Bool = false) async throws -> PartsWorld {
        let folder = parent.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        EarthFolderStore.lend(folder)
        EarthFolderStore.prepare(folder)
        let suite = folder.appendingPathComponent(Self.defaultsFile).path
        guard let defaults = UserDefaults(suiteName: suite) else { throw CocoaError(.fileWriteUnknown) }
        let database = try DatabaseStore.open(in: folder)
        let settingStore = SettingStore(database: database)
        let settings = try SettingsState(settings: settingStore, templates: TemplateStore(directory: folder.appendingPathComponent("templates")))
        settings.setLockOn(false)
        let profile = sample.settings.profile
        settings.updateProfile { entry in
            entry.name = profile.name
            entry.role = profile.role
            entry.code = profile.code
            entry.phone = profile.phone
            entry.birthdays = profile.birthdays
        }
        for entry in CompanyEntry.allCases { settings.setCompany(entry, sample.settings.company[entry.rawValue] ?? "") }
        let mailbox = SampleMailbox(sample.mail, profile: profile.name)
        let outbox = SampleOutbox(sample.mail)
        let providers: [any ConnectorProviderPort] = KeyAccess.all(checks: [], catalog: ConnectorCatalogStore.standard) + [IMAPAccess(database: database)]
        let hub = SampleHub(sample.settings, mail: mailbox.accounts,
                            sockets: providers.flatMap { $0.sockets(personal: .person(Assembly.localPerson.id)) })
        let now = sample.now
        let inbox = InboxState(mailbox: mailbox, outbox: outbox, contacts: ContactState(), directory: ContactSourceState(), clock: { now },
                               signatures: { [settings] connector in settings.signature(connector) }, quoteTexts: Assembly.quoteTexts)
        writeAreas(sample.settings.areas, into: folder, created: now)
        let assembly = try Assembly(Assembly.Seed(
            directory: folder, database: database, settingStore: settingStore, settings: settings, keychain: hub.keychain,
            connections: Connections(access: hub, setup: hub, rules: hub), inbox: inbox, events: Broadcast<MailboxEvent>(),
            receipts: ReceiptStore(database: database), stash: stash ? try diy(in: folder, defaults: defaults) : nil,
            roots: DriveRootStore(settings: settingStore),
            http: http, models: ServerModels(http: http),
            conversations: { folder.appendingPathComponent(EarthFolderStore.assistant, isDirectory: true) }, earth: { folder }, provider: provider,
            suite: suite))
        connectFolders(sample.settings.folder, assembly: assembly, in: folder)
        let session = AppSession(assembly: assembly, directory: try ShellResources(bundle: .main).directory, defaults: defaults, attention: attention)
        await inbox.start()
        if let chosen = sample.mail.folder { await inbox.selectFolder(chosen) }
        for card in sample.mail.cards {
            await inbox.open(card.message, pin: card.pin)
            await inbox.loadThreadTexts(card.message)
            if card.quotes == true {
                for item in inbox.thread(card.message) where item.quote != nil { inbox.toggleQuote(card.message, message: item.id) }
            }
            if card.recipients == true { inbox.toggleRecipients(card.message) }
        }
        var drafts: [UUID] = []
        for entry in sample.mail.compose {
            guard let id = inbox.compose(subject: entry.subject, body: entry.body) else { continue }
            inbox.edit(id) { draft in
                draft = Draft(to: entry.to, cc: entry.cc, subject: entry.subject, body: entry.body,
                              attachments: entry.attachments.map { Attachment(filename: $0.filename, mimeType: "application/octet-stream", data: Data(count: $0.sizeBytes)) },
                              from: entry.from.map { Participant(name: $0.name, address: $0.address) } ?? draft.from)
            }
            await inbox.save(id)
            drafts.append(id)
        }
        return PartsWorld(sample: sample, session: session, folder: folder, suite: suite, drafts: drafts)
    }

    private static func diy(in folder: URL, defaults: UserDefaults) throws -> DatasetShelf {
        let space = StashSpace.diy
        let shelf = try DatasetShelf(space: StashSpace(id: space.id, root: folder.appendingPathComponent(space.id, isDirectory: true), first: space.first,
                                                       currentKey: space.currentKey), defaults: defaults)
        shelf.activate()
        return shelf
    }

    private static func writeAreas(_ areas: [WorldSample.Area], into folder: URL, created: Date) {
        let store = AreaStore(folder: folder)
        let records = areas.enumerated().map { index, area in
            AreaRecord(id: AreaBoard.kind + "-" + String(index), kind: AreaBoard.kind, title: area.title, mark: area.mark, created: created)
        }
        try? store.save(records)
        let encoder = JSONEncoder()
        for (record, area) in zip(records, areas) {
            let space = StashSpace.area(id: record.id, title: record.title, mark: record.mark, in: store.areasFolder)
            let sets = area.datasets.enumerated().map { index, entry in
                let id = index == 0 ? space.first.id : "set-" + String(index)
                let store = index == 0 ? space.first.store : id + ".store"
                let link = entry.link.map { link in
                    DatasetLink(kind: AirtableDatasetAdapter.kind, connector: "airtable", space: link.spaceName, spaceName: link.spaceName, table: link.tableName,
                                tableName: link.tableName, cadence: CadenceChoice(rawValue: link.cadence)?.cadence ?? .manual, autoApply: link.autoApply)
                }
                return Dataset(id: id, name: entry.name, mark: entry.mark, store: store, link: link, packs: entry.packs)
            }
            try? FileManager.default.createDirectory(at: space.root, withIntermediateDirectories: true)
            try? encoder.encode(sets).write(to: space.datasetsFile)
        }
    }

    private static func connectFolders(_ plan: WorldSample.FolderPlan, assembly: Assembly, in folder: URL) {
        let connector = assembly.folders
        connector.scheme = plan.scheme
        try? connector.save()
        guard let path = plan.root else { return }
        let root = path.reduce(folder) { $0.appendingPathComponent($1, isDirectory: true) }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        _ = connector.choose(root)
    }

    func close() {
        UserDefaults.standard.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }
}
