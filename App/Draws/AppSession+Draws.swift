import Foundation

extension AppSession {
    func draftMail(subject: String, body: String) -> Bool {
        guard inbox.compose(subject: subject, body: body) != nil else { return false }
        desk.select("mail")
        return true
    }
}
