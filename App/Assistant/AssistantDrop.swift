import AppKit
import Assistant
import Chrome
import Core
import SwiftUI
import UniformTypeIdentifiers

enum AssistantDrop {
    static let types: [UTType] = [.fileURL, .url, .image, .html, .json, .plainText]
    static let webSchemes: Set<String> = ["http", "https"]

    static func link(_ text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains(where: \.isWhitespace) == false, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), webSchemes.contains(scheme) else { return nil }
        return url
    }

    @MainActor
    static func pasted(_ board: NSPasteboard = .general) -> [ChatState.Drop]? {
        if let files = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !files.isEmpty {
            return files.map(ChatState.Drop.file)
        }
        if let string = board.string(forType: .string) {
            return link(string).map { [.link($0)] }
        }
        if let type = board.types?.lazy.compactMap({ UTType($0.rawValue) }).first(where: { $0.conforms(to: .image) }),
           let data = board.data(forType: NSPasteboard.PasteboardType(type.identifier)) {
            return [.data(picture(data, type))]
        }
        if let html = board.string(forType: .html) {
            return [.data(Attachment(filename: name("shell.assistantAttachment.pasted", .html), mimeType: "text/html", data: Data(html.utf8)))]
        }
        return nil
    }

    static func load(_ provider: NSItemProvider, into chat: ChatState) {
        let deliver: @Sendable (ChatState.Drop?) -> Void = { drop in
            guard let drop else { return }
            Task { @MainActor in await chat.attach([drop]) }
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in deliver(url.map(ChatState.Drop.file)) }
        } else if let type = provider.registeredContentTypes.first(where: { $0.conforms(to: .image) }) {
            _ = provider.loadDataRepresentation(for: type) { data, _ in deliver(data.map { .data(picture($0, type)) }) }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in deliver(url.map(ChatState.Drop.link)) }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.html.identifier) {
            _ = provider.loadDataRepresentation(for: .html) { data, _ in
                deliver(data.map { .data(Attachment(filename: name("shell.assistantAttachment.pasted", .html), mimeType: "text/html", data: $0)) })
            }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            _ = provider.loadObject(ofClass: String.self) { text, _ in deliver(text.flatMap(link).map(ChatState.Drop.link)) }
        }
    }

    private static func picture(_ data: Data, _ type: UTType) -> Attachment {
        Attachment(filename: name("shell.assistantAttachment.picture", type), mimeType: type.preferredMIMEType ?? "", data: data)
    }

    private static func name(_ key: String, _ type: UTType) -> String {
        let stem = String(localized: String.LocalizationValue(key))
        return type.preferredFilenameExtension.map { stem + "." + $0 } ?? stem
    }
}

struct AssistantDropModifier: ViewModifier {
    let session: AppSession
    @State private var over = false

    private var files: Bool { session.assistantFiles && !session.assistantOff }

    func body(content: Content) -> some View {
        let chat = session.chat
        content
            .onDrop(of: AssistantDrop.types, isTargeted: $over) { providers in
                guard !session.assistantOff else { return false }
                for provider in providers {
                    if provider.hasItemConformingToTypeIdentifier(UTType.json.identifier),
                       !provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                        _ = provider.loadDataRepresentation(for: .json) { data, _ in
                            guard let data else { return }
                            Task { @MainActor in
                                for mention in session.dropped(data) { chat.mention(mention) }
                            }
                        }
                    } else if files {
                        AssistantDrop.load(provider, into: chat)
                    }
                }
                return true
            }
            .dropMark(over && !session.assistantOff ? .onto : nil, axis: .none)
    }
}

extension View {
    func assistantDrop(_ session: AppSession) -> some View {
        modifier(AssistantDropModifier(session: session))
    }
}
