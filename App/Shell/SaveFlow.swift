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

    static func run(title: String? = nil, name: String, types: [UTType], write: (URL) throws -> Void) -> Outcome {
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        if let title { panel.title = title }
        panel.allowedContentTypes = types
        panel.nameFieldStringValue = name
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
        do {
            try write(url)
            return .saved(url.lastPathComponent)
        } catch {
            Log.failure("FileUnsaved", detail: String(describing: error))
            return .failed(error)
        }
    }
}
