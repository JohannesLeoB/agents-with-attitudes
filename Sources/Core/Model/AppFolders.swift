import Foundation

public enum AppFolders {
    public static var system: URL { URL.applicationSupportDirectory }

    public static var support: URL { system.appending(path: AppIdentity.folder, directoryHint: .isDirectory) }
}
