import AppKit
import Core
import UniformTypeIdentifiers

@MainActor
enum SaveFlow {
    enum Outcome {
        case cancelled
        case saved(String)
        case failed(any Error)
    }

    /// The system save panel with the extension shown; nil when cancelled.
    static func target(name: String, types: [UTType], others: Bool = false, title: String? = nil) -> URL? {
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        if let title { panel.title = title }
        panel.allowedContentTypes = types
        panel.allowsOtherFileTypes = others
        panel.isExtensionHidden = false
        panel.canSelectHiddenExtension = true
        panel.nameFieldStringValue = name
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func types(of name: String) -> [UTType] {
        UTType(filenameExtension: (name as NSString).pathExtension).map { [$0] } ?? []
    }

    static func run(title: String? = nil, name: String, types: [UTType], write: (URL) throws -> Void) -> Outcome {
        guard let url = target(name: name, types: types, title: title) else { return .cancelled }
        do {
            try write(url)
            return .saved(url.lastPathComponent)
        } catch {
            Log.failure("FileUnsaved", detail: String(describing: error))
            return .failed(error)
        }
    }
}
