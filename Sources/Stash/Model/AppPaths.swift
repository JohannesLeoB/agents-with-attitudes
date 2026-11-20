import Core
import Foundation
import AppKit

public enum AppPaths {
    public static let supportURL = AppFolders.system.appendingPathComponent(Core.AppIdentity.stashFolder, isDirectory: true)

    public static let supportDir: URL = {
        try? FileManager.default.createDirectory(at: supportURL, withIntermediateDirectories: true)
        return supportURL
    }()

    public static var packsDir: URL { AppFolders.support.appendingPathComponent("packs", isDirectory: true) }
}
