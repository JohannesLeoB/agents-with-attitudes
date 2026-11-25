import AppKit
import UniformTypeIdentifiers

enum ForeignContent {
    static var panel: NSAppearance? { NSAppearance(named: .aqua) }
}

/// The system open panel, kept in one place so every caller gets the app's light panel appearance.
@MainActor
enum FilePick {
    static func files(_ types: [UTType] = [], multiple: Bool = false, folders: Bool = false, from start: URL? = nil,
                      title: String? = nil, message: String? = nil, prompt: String? = nil) -> [URL] {
        let panel = make(start: start, title: title, message: message, prompt: prompt)
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = multiple
        panel.canChooseDirectories = folders
        return panel.runModal() == .OK ? panel.urls : []
    }

    static func file(_ types: [UTType] = [], from start: URL? = nil, title: String? = nil) -> URL? {
        files(types, from: start, title: title).first
    }

    static func folder(from start: URL? = nil, title: String? = nil, message: String? = nil, prompt: String? = nil) -> URL? {
        let panel = make(start: start, title: title, message: message, prompt: prompt)
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
    }

    private static func make(start: URL?, title: String?, message: String?, prompt: String?) -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.directoryURL = start
        if let title { panel.title = title }
        if let message { panel.message = message }
        if let prompt { panel.prompt = prompt }
        return panel
    }
}
