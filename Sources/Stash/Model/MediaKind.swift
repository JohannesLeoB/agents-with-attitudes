import Foundation
import UniformTypeIdentifiers

public enum MediaKind: String, CaseIterable, Identifiable, Sendable {
    case image, pdf, video, document, other

    public var id: String { rawValue }

    public var key: String { "stash.media.kind." + rawValue }

    public static let documentTypes: [UTType] = [.text, .compositeContent, .spreadsheet, .presentation]
        + ["com.microsoft.word.doc", "com.microsoft.excel.xls", "com.microsoft.powerpoint.ppt"].compactMap { UTType($0) }

    public init(type: UTType?) {
        guard let type else {
            self = .other
            return
        }
        if type.conforms(to: .pdf) {
            self = .pdf
        } else if type.conforms(to: .image) {
            self = .image
        } else if type.conforms(to: .movie) || type.conforms(to: .video) {
            self = .video
        } else if Self.documentTypes.contains(where: { type.conforms(to: $0) }) {
            self = .document
        } else {
            self = .other
        }
    }

    public var hasPixels: Bool { self == .image || self == .video }
}
