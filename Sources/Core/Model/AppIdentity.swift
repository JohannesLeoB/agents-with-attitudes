import Foundation

public enum AppIdentity {
    public static let name = "alfa_os"
    static let bundleID = "com.johannesleoberger.alfaos"
    public static let keychainPrefix = "\(bundleID)."
    public static let folder = name
    public static let stashFolder = "DIYStash"
    public static let stashStore = "DIYStash.store"
    public static let areaStore = "Stash.store"
    public static let datasetChoiceKey = "stash.dataset.current"
    public static let estimateStoredName = "calculation"
    public static let mailAttachmentFolder = "mail-attachments"
    public static let attachmentPreviewFolder = "AttachmentPreview"
    public static let mailContactsKey = "mail.contacts"
    public static let mailPendingDraftDeletesKey = "mail.pendingDraftDeletes"
}
