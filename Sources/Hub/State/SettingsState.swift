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
    public private(set) var lockOn = false
    public private(set) var lockDelay: LockDelay = .minutes5
    @ObservationIgnored public var lockChanged: @MainActor () -> Void = {}
    public private(set) var drawsProjects = false
    public private(set) var drawsRecent: [String] = []
    /// Where Draws was left, as the area encodes it.
    public private(set) var drawsPlace: Data?
    /// The inks of the plan comparison, as the area encodes them.
    public private(set) var drawsInks: Data?
    /// Which lane sections the user folded or hid, as the shell encodes them.
    public private(set) var laneSections: Data?
    public private(set) var drawsTemplates = ""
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
        lockOn = flag(SettingsKey.lockOn) ?? false
        lockDelay = text(SettingsKey.lockDelay).flatMap(LockDelay.init(rawValue:)) ?? .minutes5
        drawsProjects = flag(SettingsKey.drawsProjects) ?? false
        drawsRecent = SettingEngine.decoded(stored[SettingsKey.drawsRecent], as: [String].self) ?? []
        drawsPlace = SettingEngine.decoded(stored[SettingsKey.drawsPlace], as: Data.self)
        drawsInks = SettingEngine.decoded(stored[SettingsKey.drawsInks], as: Data.self)
        laneSections = SettingEngine.decoded(stored[SettingsKey.laneSections], as: Data.self)
        drawsTemplates = text(SettingsKey.drawsTemplates) ?? ""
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
        guard save(SettingsKey.appearance, value.rawValue) else { return }
        appearance = value
    }

    public func setDestination(_ value: StartDestination) {
        guard save(SettingsKey.startDestination, value.rawValue) else { return }
        destination = value
    }

    public func setLockOn(_ value: Bool) {
        guard save(SettingsKey.lockOn, value) else { return }
        lockOn = value
        lockChanged()
    }

    public func setDrawsProjects(_ value: Bool) {
        guard save(SettingsKey.drawsProjects, value) else { return }
        drawsProjects = value
    }

    public func setDrawsTemplates(_ path: String) {
        guard save(SettingsKey.drawsTemplates, path) else { return }
        drawsTemplates = path
    }

    public func keepDrawsPlace(_ data: Data) {
        guard data != drawsPlace else { return }
        drawsPlace = data
        save(SettingsKey.drawsPlace, data)
    }

    public func keepDrawsInks(_ data: Data) {
        guard data != drawsInks else { return }
        drawsInks = data
        save(SettingsKey.drawsInks, data)
    }

    public func keepLaneSections(_ data: Data) {
        guard data != laneSections else { return }
        laneSections = data
        save(SettingsKey.laneSections, data)
    }

    public func noteDrawsProject(_ id: String) {
        drawsRecent = Array(([id] + drawsRecent.filter { $0 != id }).prefix(Self.drawsRecentLimit))
        save(SettingsKey.drawsRecent, drawsRecent)
    }

    public func setLockDelay(_ value: LockDelay) {
        guard save(SettingsKey.lockDelay, value.rawValue) else { return }
        lockDelay = value
        lockChanged()
    }

    public func updatePrivacy(_ change: (inout PrivacyChoices) -> Void) {
        var next = privacy
        change(&next)
        guard saveAll([(SettingsKey.loadImages, next.loadImages, privacy.loadImages),
                       (SettingsKey.assistantOff, next.assistantOff, privacy.assistantOff),
                       (SettingsKey.chatFiles, next.chatFiles, privacy.chatFiles)]) else { return }
        privacy = next
    }

    public func updateProfile(_ change: (inout UserProfile) -> Void) {
        var next = profile
        change(&next)
        storeProfile(next, finished: false)
    }

    public func finishProfile() {
        storeProfile(profile, finished: true)
    }

    private func storeProfile(_ next: UserProfile, finished: Bool) {
        var next = next
        next.name = UserProfile.normalized(next.name, finished: finished)
        next.role = UserProfile.normalized(next.role, finished: finished)
        guard saveAll([(SettingsKey.identityName, next.name, profile.name),
                       (SettingsKey.identityRole, next.role, profile.role),
                       (SettingsKey.identityCode, next.code, profile.code),
                       (SettingsKey.identityPhone, next.phone, profile.phone),
                       (SettingsKey.birthdays, next.birthdays, profile.birthdays)]) else { return }
        profile = next
    }

    public func setCompany(_ entry: CompanyEntry, _ text: String) {
        guard save(entry.storageKey, text) else { return }
        company[entry.rawValue] = text
        companyKept.insert(entry.rawValue)
    }

    public func seedCompany(_ entry: CompanyEntry, _ text: String) {
        guard !companyKept.contains(entry.rawValue), !text.isEmpty else { return }
        setCompany(entry, text)
    }

    public func setUndoSend(_ value: UndoSend) {
        guard save(SettingsKey.undoSend, value.rawValue) else { return }
        undoSend = value
    }

    public func setStoreAttachments(_ value: Bool) {
        guard save(SettingsKey.mailStoreAttachments, value) else { return }
        mailStore.attachments = value
    }

    public func setStoreLimit(_ value: MailStoreLimit) {
        guard save(SettingsKey.mailStoreLimit, value.rawValue) else { return }
        mailStore.limit = value
    }

    public func setStoreFolder(_ value: Data?) throws {
        if let value {
            try settings.store(value, forKey: SettingsKey.mailStoreFolder)
        } else {
            try settings.remove(key: SettingsKey.mailStoreFolder)
        }
        mailStore.folder = value
    }

    public func setGait(_ value: Gait) {
        guard save(SettingsKey.gait, value.rawValue) else { return }
        gait = value
    }

    public func setImprint(_ entry: ImprintEntry, _ text: String) {
        guard save(entry.storageKey, text) else { return }
        imprint[entry.rawValue] = text
    }

    public func display(_ connector: Connector.ID) -> MailboxDisplay {
        mailboxDisplays[connector] ?? .ownName
    }

    public func setDisplay(_ value: MailboxDisplay, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxDisplay(connector), value.rawValue) else { return }
        mailboxDisplays[connector] = value
    }

    public func mailboxName(_ connector: Connector.ID) -> String {
        mailboxNames[connector] ?? ""
    }

    public func setMailboxName(_ value: String, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxName(connector), value) else { return }
        mailboxNames[connector] = value
    }

    public func signature(_ connector: Connector.ID) -> MailboxSignature? {
        mailboxSignatures[connector].map {
            MailboxSignature(text: $0, onCompose: signaturesOnCompose[connector] ?? true, aboveQuote: signaturesAbove[connector] ?? false)
        }
    }

    public func setSignature(_ value: String, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxSignature(connector), value) else { return }
        mailboxSignatures[connector] = value
    }

    public func setSignatureOnCompose(_ value: Bool, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxSignatureCompose(connector), value) else { return }
        signaturesOnCompose[connector] = value
    }

    public func setSignatureAboveQuote(_ value: Bool, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxSignatureAbove(connector), value) else { return }
        signaturesAbove[connector] = value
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
        guard save(SettingsKey.mailboxRange(connector), value.rawValue) else { return }
        mailboxRanges[connector] = value
    }

    public func serverCopy(_ connector: Connector.ID) -> ServerCopy {
        serverCopies[connector] ?? .standard
    }

    public func setServerCopy(_ value: ServerCopy, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxServerCopy(connector), value.rawValue) else { return }
        serverCopies[connector] = value
    }

    public func loadImages(_ connector: Connector.ID) -> Bool {
        mailboxImages[connector] ?? privacy.loadImages
    }

    public func setLoadImages(_ value: Bool, for connector: Connector.ID) {
        guard save(SettingsKey.mailboxImages(connector), value) else { return }
        mailboxImages[connector] = value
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

    @discardableResult
    private func save<V: Encodable>(_ key: String, _ value: V) -> Bool {
        do {
            try settings.store(value, forKey: key)
            return true
        } catch {
            saveFailed(error)
            return false
        }
    }

    private func saveAll(_ writes: [(key: String, value: any Encodable, old: any Encodable)]) -> Bool {
        for (index, write) in writes.enumerated() {
            guard save(write.key, write.value) else {
                for done in writes[..<index] { try? settings.store(done.old, forKey: done.key) }
                return false
            }
        }
        return true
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
