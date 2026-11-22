import Core
import Foundation

public protocol AttachmentPort: Sendable {
    func save(_ url: URL) async throws -> AttachmentRef
    func save(_ file: Attachment) throws -> AttachmentRef
    func sweep(_ paths: Set<String>)
}
