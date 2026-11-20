import Core
import Foundation
import AppKit

public enum AppPaths {
    public static let supportURL = AppFolders.system.appendingPathComponent(Core.AppIdentity.stashFolder, isDirectory: true)

    public static let supportDir: URL = {
        try? FileManager.default.createDirectory(at: supportURL, withIntermediateDirectories: true)
        return supportURL
    }()

    public static let imagesDir: URL = {
        let dir = supportDir.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    public static var packsDir: URL { AppFolders.support.appendingPathComponent("packs", isDirectory: true) }

    public static var proposalsDir: URL { supportDir.appendingPathComponent("Vorschlaege", isDirectory: true) }

    public static var seedDir: URL? { Bundle.main.resourceURL?.appendingPathComponent("Seed", isDirectory: true) }
}
