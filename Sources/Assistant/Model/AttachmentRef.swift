import Estimate
import Foundation
import Hub

public struct AttachmentRef: Codable, Sendable, Equatable, Hashable {
    public var fileName: String
    public var mimeType: String
    var byteCount: Int
    var relativePath: String
    var sha256: String

    init(fileName: String, mimeType: String, byteCount: Int, relativePath: String, sha256: String) {
        self.fileName = fileName
        self.mimeType = mimeType
        self.byteCount = byteCount
        self.relativePath = relativePath
        self.sha256 = sha256
    }
}
