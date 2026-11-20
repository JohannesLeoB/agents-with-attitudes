import Core
import Foundation
import UniformTypeIdentifiers

enum MailDraftResult {
    case drafted
    case unreadable
    case noAccount
}

extension AppSession {
    func draftMail(subject: String, body: String, file: URL?) -> MailDraftResult {
        var data: Data?
        if let file {
            do { data = try Data(contentsOf: file) } catch {
                Log.failure("MailAttachmentUnread", detail: String(describing: error))
                return .unreadable
            }
        }
        guard let id = inbox.compose(subject: subject, body: body) else { return .noAccount }
        if let file, let data {
            let type = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? UTType.data.preferredMIMEType ?? ""
            inbox.attach(id, filename: file.lastPathComponent, mimeType: type, data: data)
        }
        desk.select("mail")
        return .drafted
    }
}
