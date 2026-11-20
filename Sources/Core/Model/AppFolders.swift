import Foundation

public enum AppFolders {
    public static var system: URL { URL.applicationSupportDirectory }

    public static var support: URL { system.appending(path: AppIdentity.folder, directoryHint: .isDirectory) }

    public static let proposals = "Vorschlaege"
    public static let lists = "Listen"
}
