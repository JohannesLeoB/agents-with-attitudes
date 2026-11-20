import Core
import Foundation

public enum Owner: Hashable, Codable, Sendable {
    case person(Person.ID)
    case company
}
