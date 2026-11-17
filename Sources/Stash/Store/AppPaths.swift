import Core
import Foundation
import AppKit

enum AppPaths {
    static let supportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(Core.AppIdentity.stashFolder, isDirectory: true)

    static let supportDir: URL = {
        try? FileManager.default.createDirectory(at: supportURL, withIntermediateDirectories: true)
        return supportURL
    }()

    static let storeURL = supportDir.appendingPathComponent(Core.AppIdentity.stashStore)

    static let imagesDir: URL = {
        let dir = supportDir.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static var packsDir: URL { supportURL.deletingLastPathComponent().appendingPathComponent(Core.AppIdentity.folder, isDirectory: true).appendingPathComponent("packs", isDirectory: true) }

    static var proposalsDir: URL { supportDir.appendingPathComponent("Vorschlaege", isDirectory: true) }

    static var seedDir: URL? { Bundle.main.resourceURL?.appendingPathComponent("Seed", isDirectory: true) }
}
