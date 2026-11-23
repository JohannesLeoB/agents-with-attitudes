import Foundation

enum SettingsKey {
    static let appearance = "appearance"
    static let startDestination = "settings.startView"
    static let lockOn = "settings.lock.on"
    static let lockDelay = "settings.lock.delay"
    static let drawsProjects = "settings.draws.projects"
    static let drawsTemplates = "settings.draws.templates"
    static let drawsRecent = "settings.draws.recent"
    static let drawsPlace = "settings.draws.place"
    static let drawsInks = "settings.draws.inks"
    static let laneSections = "settings.lane.sections"
    static let loadImages = "settings.privacy.loadImages"
    static let assistantOff = "settings.privacy.assistantOff"
    static let chatFiles = "settings.privacy.chatFiles"
    static let birthdays = "settings.identity.birthdays"
    static let identityName = "settings.identity.name"
    static let identityRole = "settings.identity.role"
    static let identityCode = "settings.identity.code"
    static let identityPhone = "settings.identity.phone"
    static let legacyImportDone = "import.legacy.done"
    static let mailStoreAttachments = "settings.mailStore.attachments"
    static let mailStoreLimit = "settings.mailStore.limit"
    static let mailStoreFolder = "settings.mailStore.folder"
    static let undoSend = "settings.mail.undoSend"
    static let gait = "settings.gait"

    static func companyEntry(_ id: String) -> String { "settings.company." + id }

    static func imprintEntry(_ id: String) -> String { "settings.imprint." + id }

    static let mailboxDisplayPrefix = "settings.mailbox.display."

    static func mailboxDisplay(_ connector: String) -> String { mailboxDisplayPrefix + connector }

    static let mailboxNamePrefix = "settings.mailbox.name."

    static func mailboxName(_ connector: String) -> String { mailboxNamePrefix + connector }

    static let mailboxRangePrefix = "settings.mailbox.range."

    static func mailboxRange(_ connector: String) -> String { mailboxRangePrefix + connector }

    static let mailboxServerCopyPrefix = "settings.mailbox.serverCopy."

    static let mailboxImagesPrefix = "settings.mailbox.images."

    static func mailboxImages(_ connector: String) -> String { mailboxImagesPrefix + connector }

    static func mailboxServerCopy(_ connector: String) -> String { mailboxServerCopyPrefix + connector }

    static let mailboxSignaturePrefix = "settings.mailbox.signature."

    static func mailboxSignature(_ connector: String) -> String { mailboxSignaturePrefix + connector }

    static let mailboxSignatureComposePrefix = "settings.mailbox.signatureNew."

    static func mailboxSignatureCompose(_ connector: String) -> String { mailboxSignatureComposePrefix + connector }

    static let mailboxSignatureAbovePrefix = "settings.mailbox.signatureAbove."

    static func mailboxSignatureAbove(_ connector: String) -> String { mailboxSignatureAbovePrefix + connector }

    static func contactSource(_ id: String) -> String { "settings.contacts.source." + id }

    static func contactCache(_ id: String) -> String { "contacts.cache." + id }
}
