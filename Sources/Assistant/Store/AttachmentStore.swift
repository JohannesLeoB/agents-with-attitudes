import Core
import CryptoKit
import Design
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct AttachmentStore: AttachmentPort {
    static let imageLongEdge = 1568
    static let imageByteLimit = 4_000_000
    static let documentByteLimit = Tokens.Count.chatDocumentByteLimit
    static let wireImageTypes: Set<String> = ["image/jpeg", "image/png", "image/gif", "image/webp"]
    static let textCharacterLimit = Tokens.Count.chatTextCharacterLimit

    private let root: URL

    public init(root: URL) {
        self.root = root
    }

    static func mimeType(of url: URL) -> String {
        UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
    }

    var directory: URL { root.appendingPathComponent("chat-attachments", isDirectory: true) }

    public func save(_ url: URL) async throws -> AttachmentRef {
        let name = url.lastPathComponent
        let mime = Self.mimeType(of: url)
        guard let kind = AttachmentKind(mimeType: mime) else { throw AttachmentFailure.unsupported(name) }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        if kind == .pdf, let size, size > Self.documentByteLimit { throw AttachmentFailure.tooLarge(name) }
        guard let data = try? Data(contentsOf: url) else { throw AttachmentFailure.unreadable(name) }
        return try save(Attachment(filename: name, mimeType: mime, data: data))
    }

    public func sweep(keeping paths: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where paths.contains(file.lastPathComponent) == false {
            do {
                try FileManager.default.removeItem(at: file)
            } catch {
                Log.failure("AttachmentUnswept", detail: String(describing: error))
            }
        }
    }

    public func save(_ file: Attachment) throws -> AttachmentRef {
        guard let kind = AttachmentKind(mimeType: file.mimeType) else { throw AttachmentFailure.unsupported(file.filename) }
        var mime = file.mimeType
        var data = file.data
        switch kind {
        case .image:
            if Self.wireImageTypes.contains(mime) == false || data.count > Self.imageByteLimit {
                guard let jpeg = Self.jpegData(from: data) else { throw AttachmentFailure.unreadable(file.filename) }
                data = jpeg
                mime = "image/jpeg"
            }
            if data.count > Self.imageByteLimit { throw AttachmentFailure.tooLarge(file.filename) }
        case .pdf:
            if data.count > Self.documentByteLimit { throw AttachmentFailure.tooLarge(file.filename) }
        case .text:
            guard let text = String(data: data, encoding: .utf8) else { throw AttachmentFailure.unreadable(file.filename) }
            if text.count > Self.textCharacterLimit { throw AttachmentFailure.tooLarge(file.filename) }
        case .link:
            guard let text = String(data: data, encoding: .utf8), URL(string: text)?.scheme != nil else {
                throw AttachmentFailure.unreadable(file.filename)
            }
        }
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let ext = kind == .link ? "" : mime == file.mimeType ? (file.filename as NSString).pathExtension : "jpg"
        let name = ext.isEmpty ? digest : digest + "." + ext
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) == false { try data.write(to: url, options: .atomic) }
        return AttachmentRef(fileName: file.filename, mimeType: mime, byteCount: data.count, relativePath: name, sha256: digest)
    }

    public func data(for ref: AttachmentRef) -> Data? {
        try? Data(contentsOf: url(for: ref))
    }

    public func url(for ref: AttachmentRef) -> URL {
        directory.appendingPathComponent(ref.relativePath)
    }

    static func jpegData(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: imageLongEdge,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
