import Core
import Foundation
import AppKit

public enum AppPaths {
    public static let supportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(Core.AppIdentity.stashFolder, isDirectory: true)

    public static let supportDir: URL = {
        try? FileManager.default.createDirectory(at: supportURL, withIntermediateDirectories: true)
        return supportURL
    }()

    public static let storeURL = supportDir.appendingPathComponent(Core.AppIdentity.stashStore)

    public static let imagesDir: URL = {
        let dir = supportDir.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    public static var packsDir: URL { supportURL.deletingLastPathComponent().appendingPathComponent(Core.AppIdentity.folder, isDirectory: true).appendingPathComponent("packs", isDirectory: true) }

    public static var proposalsDir: URL { supportDir.appendingPathComponent("Vorschlaege", isDirectory: true) }

    public static var seedDir: URL? { Bundle.main.resourceURL?.appendingPathComponent("Seed", isDirectory: true) }
}
