import Core
import Foundation
import UniformTypeIdentifiers

extension AppSession {
    func draftMail(subject: String, body: String, file: URL?) -> Bool {
        var data: Data?
        if let file {
            do { data = try Data(contentsOf: file) } catch {
                Log.failure("MailAttachmentUnread", detail: String(describing: error))
                return false
            }
        }
        guard let id = inbox.compose(subject: subject, body: body) else { return false }
        if let file, let data {
            let type = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? UTType.data.preferredMIMEType ?? ""
            inbox.attach(id, filename: file.lastPathComponent, mimeType: type, data: data)
        }
        desk.select("mail")
        return true
    }
}
