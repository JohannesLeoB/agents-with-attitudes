import AppKit
import Core

struct SnapshotElement: Encodable {
    let role: String
    let label: String
    let help: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
}

struct SnapshotSheet: Encodable {
    let build: String
    let width: Double
    let height: Double
    let elements: [SnapshotElement]
}

@MainActor
enum WindowSnapshot {
    static func save() {
        guard let window = NSApp.mainWindow ?? NSApp.keyWindow,
              let view = window.contentView?.superview ?? window.contentView,
              let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        var elements: [SnapshotElement] = []
        collect(window, frame: window.frame, into: &elements)
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let sheet = SnapshotSheet(build: build, width: Double(window.frame.width), height: Double(window.frame.height), elements: elements)
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let name = "snapshot_" + build + "_" + formatter.string(from: Date())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            guard let png = image.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: folder.appendingPathComponent(name + ".png"))
            try encoder.encode(sheet).write(to: folder.appendingPathComponent(name + ".json"))
        } catch {
            Log.failure("SnapshotUnsaved", detail: String(describing: error))
            NSSound.beep()
        }
    }

    private static func collect(_ item: Any, frame: NSRect, into elements: inout [SnapshotElement]) {
        guard let node = item as? any NSAccessibilityProtocol else { return }
        let box = node.accessibilityFrame()
        let label = node.accessibilityLabel() ?? node.accessibilityTitle() ?? ""
        let help = node.accessibilityHelp() ?? ""
        if box.width > 0, box.height > 0, !(label.isEmpty && help.isEmpty) {
            elements.append(SnapshotElement(role: node.accessibilityRole()?.rawValue ?? "", label: label, help: help,
                                            x: Double(box.minX - frame.minX), y: Double(frame.maxY - box.maxY),
                                            width: Double(box.width), height: Double(box.height)))
        }
        for child in node.accessibilityChildren() ?? [] {
            collect(child, frame: frame, into: &elements)
        }
    }
}
