import Core
import Foundation
import Hub
import Storage

public protocol AttachmentPort: Sendable {
    func save(_ url: URL) async throws -> AttachmentRef
    func save(_ file: Attachment) throws -> AttachmentRef
    func sweep(keeping paths: Set<String>)
}
