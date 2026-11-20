import Foundation

enum ContactMatch: Equatable, Sendable {
    case unique(id: String, name: String?)
    case none
    case ambiguous([Candidate])
    case contactPersonOnly(Candidate)

    struct Candidate: Equatable, Sendable, Identifiable {
        let id: String
        let name: String?
        let isContactPerson: Bool

        init(id: String, name: String?, isContactPerson: Bool = false) {
            self.id = id
            self.name = name
            self.isContactPerson = isContactPerson
        }
    }
}
