import Foundation
import AppKit

enum AppPaths {
    static let supportDir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("DIYStash", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static let storeURL = supportDir.appendingPathComponent("DIYStash.store")

    static let imagesDir: URL = {
        let dir = supportDir.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static var packsDir: URL { supportDir.deletingLastPathComponent().appendingPathComponent("alfa_os", isDirectory: true).appendingPathComponent("packs", isDirectory: true) }

    static var proposalsDir: URL { supportDir.appendingPathComponent("Vorschlaege", isDirectory: true) }

    static var diagnosticsURL: URL { supportDir.appendingPathComponent("Diagnostics", isDirectory: true).appendingPathComponent("journal.jsonl") }

    static var seedDir: URL? { Bundle.main.resourceURL?.appendingPathComponent("Seed", isDirectory: true) }
}
