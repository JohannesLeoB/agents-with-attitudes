enum AttachmentKind: Equatable, Sendable {
    case image, pdf, text, link

    static let linkType = "text/uri-list"

    init?(mimeType mime: String) {
        if mime == Self.linkType { self = .link }
        else if mime.hasPrefix("image/") { self = .image }
        else if mime == "application/pdf" { self = .pdf }
        else if mime.hasPrefix("text/") || mime == "application/json" { self = .text }
        else { return nil }
    }
}

public enum AttachmentFailure: Error, Equatable {
    case unsupported(String)
    case tooLarge(String)
    case unreadable(String)
}
