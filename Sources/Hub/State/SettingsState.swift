import Core
import Design
import Foundation
import Observation

@MainActor @Observable
public final class SettingsState {
    static let drawsRecentLimit = 5

    public private(set) var group: SettingsGroup = .connections
    public private(set) var front: String?
    public private(set) var opened = 0
    public private(set) var toast: String?
    public private(set) var toastName: String?
    public private(set) var toastSerial = 0
    public private(set) var toastFailed = false
    public private(set) var toastRetry: (@MainActor () -> Void)?
    public private(set) var toastUndo: (@MainActor () -> Void)?
    public private(set) var appearance: AppearanceChoice = .system
    public private(set) var destination: StartDestination = .mail
    public private(set) var lockOn = true
    public private(set) var lockDelay: LockDelay = .minutes5
    public private(set) var drawsProjects = false
    public private(set) var drawsRecent: [String] = []
    public private(set) var privacy = PrivacyChoices()
    public private(set) var templates: [TemplateFile] = []
    public private(set) var profile = UserProfile()
    public private(set) var company: [String: String] = [:]
    @ObservationIgnored private var companyKept: Set<String> = []
    public private(set) var imprint: [String: String] = [:]
    public private(set) var mailStore = MailStoreSettings()
    public private(set) var undoSend = UndoSend.standard
    public private(set) var gait: Gait = .playful
    private(set) var mailboxDisplays: [Connector.ID: MailboxDisplay] = [:]
    private(set) var mailboxRanges: [Connector.ID: MailboxRange] = [:]
    private(set) var serverCopies: [Connector.ID: ServerCopy] = [:]
    private(set) var mailboxImages: [Connector.ID: Bool] = [:]
    private(set) var mailboxNames: [Connector.ID: String] = [:]
    private(set) var mailboxSignatures: [Connector.ID: String] = [:]
    private(set) var signaturesOnCompose: [Connector.ID: Bool] = [:]
    private(set) var signaturesAbove: [Connector.ID: Bool] = [:]

    @ObservationIgnored private let settings: any SettingPort
    @ObservationIgnored private let templateStore: any TemplatePort

    var hasTemplates: Bool { !templates.isEmpty }

    public var currentTemplate: TemplateFile? { templates.first }

    public var currentTemplateText: String? { currentTemplate.flatMap(templateStore.text) }

    public func addTemplate(from url: URL) -> Bool {
        let added = (try? templateStore.add(from: url)) != nil
        templates = templateStore.templates
        return added
    }

    public func removeTemplate(_ template: TemplateFile) -> Bool {
        let removed = (try? templateStore.remove(template)) != nil
        templates = templateStore.templates
        return removed
    }

    public func detailKey(of section: SettingsSection) -> String? {
        section == .templates && hasTemplates ? nil : section.detailKey
    }

    public init(settings: any SettingPort, templates: any TemplatePort) throws {
        self.settings = settings
        templateStore = templates
        self.templates = templates.templates
        front = SettingsEntry.service("google").id
        let stored = try settings.all()
        func text(_ key: String) -> String? { SettingEngine.decoded(stored[key], as: String.self) }
        func flag(_ key: String) -> Bool? { SettingEngine.decoded(stored[key], as: Bool.self) }
        appearance = text(SettingsKey.appearance).flatMap(AppearanceChoice.init(rawValue:)) ?? .system
        destination = StartDestination.stored(text(SettingsKey.startDestination))
        lockOn = flag(SettingsKey.lockOn) ?? true
        lockDelay = text(SettingsKey.lockDelay).flatMap(LockDelay.init(rawValue:)) ?? .minutes5
        drawsProjects = flag(SettingsKey.drawsProjects) ?? false
        drawsRecent = SettingEngine.decoded(stored[SettingsKey.drawsRecent], as: [String].self) ?? []
        privacy = PrivacyChoices(
            loadImages: flag(SettingsKey.loadImages) ?? false,
            assistantOff: flag(SettingsKey.assistantOff) ?? false,
            chatFiles: flag(SettingsKey.chatFiles) ?? true)
        profile = UserProfile(
            name: UserProfile.normalized(text(SettingsKey.identityName) ?? "", finished: true),
            role: UserProfile.normalized(text(SettingsKey.identityRole) ?? "", finished: true),
            code: text(SettingsKey.identityCode) ?? "", phone: text(SettingsKey.identityPhone) ?? "",
            birthdays: flag(SettingsKey.birthdays) ?? false)
        mailStore = MailStoreSettings(
            attachments: flag(SettingsKey.mailStoreAttachments) ?? false,
            limit: text(SettingsKey.mailStoreLimit).flatMap(MailStoreLimit.init(rawValue:)) ?? .standard,
            folder: SettingEngine.decoded(stored[SettingsKey.mailStoreFolder], as: Data.self))
        undoSend = text(SettingsKey.undoSend).flatMap(UndoSend.init(rawValue:)) ?? .standard
        gait = text(SettingsKey.gait).flatMap(Gait.init(rawValue:)) ?? .playful
        for entry in CompanyEntry.allCases {
            let value = text(entry.storageKey)
            company[entry.rawValue] = value ?? ""
            if value != nil { companyKept.insert(entry.rawValue) }
        }
        for entry in ImprintEntry.allCases { imprint[entry.rawValue] = text(entry.storageKey) ?? "" }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxDisplayPrefix) {
            if let display = text(key).flatMap(MailboxDisplay.init(rawValue:)) {
                mailboxDisplays[String(key.dropFirst(SettingsKey.mailboxDisplayPrefix.count))] = display
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxNamePrefix) {
            if let name = text(key) {
                mailboxNames[String(key.dropFirst(SettingsKey.mailboxNamePrefix.count))] = name
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxSignaturePrefix) {
            if let signature = text(key) {
                mailboxSignatures[String(key.dropFirst(SettingsKey.mailboxSignaturePrefix.count))] = signature
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxSignatureComposePrefix) {
            if let value = flag(key) {
                signaturesOnCompose[String(key.dropFirst(SettingsKey.mailboxSignatureComposePrefix.count))] = value
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxSignatureAbovePrefix) {
            if let value = flag(key) {
                signaturesAbove[String(key.dropFirst(SettingsKey.mailboxSignatureAbovePrefix.count))] = value
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxRangePrefix) {
            if let range = text(key).flatMap(MailboxRange.init(rawValue:)) {
                mailboxRanges[String(key.dropFirst(SettingsKey.mailboxRangePrefix.count))] = range
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxServerCopyPrefix) {
            if let copy = text(key).flatMap(ServerCopy.init(rawValue:)) {
                serverCopies[String(key.dropFirst(SettingsKey.mailboxServerCopyPrefix.count))] = copy
            }
        }
        for key in stored.keys where key.hasPrefix(SettingsKey.mailboxImagesPrefix) {
            if let value = flag(key) {
                mailboxImages[String(key.dropFirst(SettingsKey.mailboxImagesPrefix.count))] = value
            }
        }
    }

    public func setAppearance(_ value: AppearanceChoice) {
        appearance = value
        save(SettingsKey.appearance, value.rawValue)
    }

    public func setDestination(_ value: StartDestination) {
        destination = value
        save(SettingsKey.startDestination, value.rawValue)
    }

    public func setLockOn(_ value: Bool) {
        lockOn = value
        save(SettingsKey.lockOn, value)
    }

    public func setDrawsProjects(_ value: Bool) {
        drawsProjects = value
        save(SettingsKey.drawsProjects, value)
    }

    public func noteDrawsProject(_ id: String) {
        drawsRecent = Array(([id] + drawsRecent.filter { $0 != id }).prefix(Self.drawsRecentLimit))
        save(SettingsKey.drawsRecent, drawsRecent)
    }

    public func setLockDelay(_ value: LockDelay) {
        lockDelay = value
        save(SettingsKey.lockDelay, value.rawValue)
    }

    public func updatePrivacy(_ change: (inout PrivacyChoices) -> Void) {
        change(&privacy)
        save(SettingsKey.loadImages, privacy.loadImages)
        save(SettingsKey.assistantOff, privacy.assistantOff)
        save(SettingsKey.chatFiles, privacy.chatFiles)
    }

    public func updateProfile(_ change: (inout UserProfile) -> Void) {
        change(&profile)
        storeProfile(finished: false)
    }

    public func finishProfile() {
        storeProfile(finished: true)
    }

    private func storeProfile(finished: Bool) {
        profile.name = UserProfile.normalized(profile.name, finished: finished)
        profile.role = UserProfile.normalized(profile.role, finished: finished)
        save(SettingsKey.identityName, profile.name)
        save(SettingsKey.identityRole, profile.role)
        save(SettingsKey.identityCode, profile.code)
        save(SettingsKey.identityPhone, profile.phone)
        save(SettingsKey.birthdays, profile.birthdays)
    }

    public func setCompany(_ entry: CompanyEntry, _ text: String) {
        company[entry.rawValue] = text
        companyKept.insert(entry.rawValue)
        save(entry.storageKey, text)
    }

    public func seedCompany(_ entry: CompanyEntry, _ text: String) {
        guard !companyKept.contains(entry.rawValue), !text.isEmpty else { return }
        setCompany(entry, text)
    }

    public func setUndoSend(_ value: UndoSend) {
        undoSend = value
        save(SettingsKey.undoSend, value.rawValue)
    }

    public func setStoreAttachments(_ value: Bool) {
        mailStore.attachments = value
        save(SettingsKey.mailStoreAttachments, value)
    }

    public func setStoreLimit(_ value: MailStoreLimit) {
        mailStore.limit = value
        save(SettingsKey.mailStoreLimit, value.rawValue)
    }

    public func setStoreFolder(_ value: Data?) {
        mailStore.folder = value
        guard let value else {
            erase(SettingsKey.mailStoreFolder)
            return
        }
        save(SettingsKey.mailStoreFolder, value)
    }

    public func setGait(_ value: Gait) {
        gait = value
        save(SettingsKey.gait, value.rawValue)
    }

    public func setImprint(_ entry: ImprintEntry, _ text: String) {
        imprint[entry.rawValue] = text
        save(entry.storageKey, text)
    }

    public func display(_ connector: Connector.ID) -> MailboxDisplay {
        mailboxDisplays[connector] ?? .ownName
    }

    public func setDisplay(_ value: MailboxDisplay, for connector: Connector.ID) {
        mailboxDisplays[connector] = value
        save(SettingsKey.mailboxDisplay(connector), value.rawValue)
    }

    public func mailboxName(_ connector: Connector.ID) -> String {
        mailboxNames[connector] ?? ""
    }

    public func setMailboxName(_ value: String, for connector: Connector.ID) {
        mailboxNames[connector] = value
        save(SettingsKey.mailboxName(connector), value)
    }

    public func signature(_ connector: Connector.ID) -> MailboxSignature? {
        mailboxSignatures[connector].map {
            MailboxSignature(text: $0, onCompose: signaturesOnCompose[connector] ?? true, aboveQuote: signaturesAbove[connector] ?? false)
        }
    }

    public func setSignature(_ value: String, for connector: Connector.ID) {
        mailboxSignatures[connector] = value
        save(SettingsKey.mailboxSignature(connector), value)
    }

    public func setSignatureOnCompose(_ value: Bool, for connector: Connector.ID) {
        signaturesOnCompose[connector] = value
        save(SettingsKey.mailboxSignatureCompose(connector), value)
    }

    public func setSignatureAboveQuote(_ value: Bool, for connector: Connector.ID) {
        signaturesAbove[connector] = value
        save(SettingsKey.mailboxSignatureAbove(connector), value)
    }

    public func removeSignature(for connector: Connector.ID) {
        clearSignature(connector)
    }

    private func clearSignature(_ connector: Connector.ID) {
        mailboxSignatures[connector] = nil
        signaturesOnCompose[connector] = nil
        signaturesAbove[connector] = nil
        erase(SettingsKey.mailboxSignature(connector))
        erase(SettingsKey.mailboxSignatureCompose(connector))
        erase(SettingsKey.mailboxSignatureAbove(connector))
    }

    public func range(_ connector: Connector.ID) -> MailboxRange {
        mailboxRanges[connector] ?? .standard
    }

    public func setRange(_ value: MailboxRange, for connector: Connector.ID) {
        mailboxRanges[connector] = value
        save(SettingsKey.mailboxRange(connector), value.rawValue)
    }

    public func serverCopy(_ connector: Connector.ID) -> ServerCopy {
        serverCopies[connector] ?? .standard
    }

    public func setServerCopy(_ value: ServerCopy, for connector: Connector.ID) {
        serverCopies[connector] = value
        save(SettingsKey.mailboxServerCopy(connector), value.rawValue)
    }

    public func loadImages(_ connector: Connector.ID) -> Bool {
        mailboxImages[connector] ?? privacy.loadImages
    }

    public func setLoadImages(_ value: Bool, for connector: Connector.ID) {
        mailboxImages[connector] = value
        save(SettingsKey.mailboxImages(connector), value)
    }

    public func forget(_ connector: Connector.ID) {
        mailboxImages[connector] = nil
        erase(SettingsKey.mailboxImages(connector))
        mailboxDisplays[connector] = nil
        mailboxRanges[connector] = nil
        serverCopies[connector] = nil
        erase(SettingsKey.mailboxServerCopy(connector))
        mailboxNames[connector] = nil
        erase(SettingsKey.mailboxName(connector))
        erase(SettingsKey.mailboxDisplay(connector))
        erase(SettingsKey.mailboxRange(connector))
        clearSignature(connector)
        let source = ContactSource.googleID(connector)
        erase(SettingsKey.contactSource(source))
        erase(SettingsKey.contactCache(source))
    }

    public func select(_ next: SettingsGroup, showing card: String?) {
        group = next
        front = card
        if card != nil { opened += 1 }
    }

    public func show(_ entry: SettingsEntry) {
        select(entry.group, showing: entry.id)
    }

    public func open(_ id: String) {
        front = id
        opened += 1
    }

    public func close() {
        front = nil
    }

    public func notify(_ key: String, name: String? = nil, failed: Bool = false, retry: (@MainActor () -> Void)? = nil,
                       undo: (@MainActor () -> Void)? = nil) {
        toast = key
        toastName = name
        toastFailed = failed
        toastRetry = retry
        toastUndo = undo
        toastSerial += 1
    }

    public func dismissToast() {
        toast = nil
        toastName = nil
        toastFailed = false
        toastRetry = nil
        toastUndo = nil
    }

    private func save<V: Encodable>(_ key: String, _ value: V) {
        do {
            try settings.store(value, forKey: key)
        } catch {
            saveFailed(error)
        }
    }

    private func erase(_ key: String) {
        do {
            try settings.remove(key: key)
        } catch {
            saveFailed(error)
        }
    }

    private func saveFailed(_ error: any Error) {
        fail(error.localizedDescription)
    }

    public func fail(_ reason: String) {
        notify(Self.failedKey, name: reason, failed: true)
    }

    public func failed() {
        notify(Self.notDoneKey, failed: true)
    }

    public static let failedKey = "settings.failed.title"
    public static let notDoneKey = "settings.failed.notDone"
    public static let unreadableKey = "settings.failed.unreadable"
    public static let noResponseKey = "settings.failed.unknown"
}

@MainActor @Observable
public final class ContactSourceState {
    public private(set) var feeds: [ContactFeed] = []
    private var switches: [String: Bool] = [:]
    private var cached: [String: [ContactPerson]] = [:]

    @ObservationIgnored private let settings: (any SettingPort)?

    public init(settings: (any SettingPort)? = nil) {
        self.settings = settings
        load(ContactSource.mail.id)
    }

    public func configure(_ next: [ContactFeed]) {
        feeds = next
        for feed in next {
            load(feed.source.id)
            if let stored = try? settings?.value(SettingsKey.contactCache(feed.source.id), as: [ContactPerson].self) {
                cached[feed.source.id] = stored
            }
        }
    }

    public func isOn(_ id: String) -> Bool { switches[id] ?? true }

    public func set(_ id: String, on: Bool) throws {
        let before = switches[id]
        switches[id] = on
        do {
            try settings?.store(on, forKey: SettingsKey.contactSource(id))
        } catch {
            switches[id] = before
            throw error
        }
    }

    public var people: [ContactPerson] {
        ContactMergeEngine.merge(feeds.filter { isOn($0.source.id) }.map { cached[$0.source.id] ?? [] })
    }

    @discardableResult
    public func refresh() async -> Bool {
        var saved = true
        for feed in feeds where isOn(feed.source.id) {
            let fetched: [ContactPerson]
            do {
                fetched = try await feed.port.people()
            } catch {
                Log.failure("ContactsNotFetched", detail: String(describing: error))
                continue
            }
            cached[feed.source.id] = fetched
            do {
                try settings?.store(fetched, forKey: SettingsKey.contactCache(feed.source.id))
            } catch {
                saved = false
            }
        }
        return saved
    }

    private func load(_ id: String) {
        if let stored = try? settings?.value(SettingsKey.contactSource(id), as: Bool.self) { switches[id] = stored }
    }
}

@MainActor @Observable
public final class ExportState {
    public private(set) var running = false

    @ObservationIgnored private let port: any ExportPort

    public init(port: any ExportPort) {
        self.port = port
    }

    public var canRun: Bool { port.isAvailable }

    public var fileName: String { ExportEngine.fileName(at: Date()) }

    public func run(to url: URL) async -> Bool {
        guard !running else { return false }
        running = true
        defer { running = false }
        let port = self.port
        let now = Date()
        return await Task.detached(priority: .utility) { () -> Bool in
            do {
                let source = try port.collect(at: now)
                let archive = try ZipArchive.archive(ExportEngine.files(from: source), at: now)
                try port.save(archive, to: url)
                return true
            } catch {
                return false
            }
        }.value
    }
}
