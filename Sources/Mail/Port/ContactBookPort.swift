import Foundation
import Hub

public protocol ContactBookPort {
    func load() throws -> [Contact]
    func save(_ contacts: [Contact]) throws
}
