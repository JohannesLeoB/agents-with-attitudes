import Core
import Foundation

/// Where Draws keeps work without a project in the app's own store.
enum DrawsWorks {
    static func folder() -> URL {
        let draws = AppFolders.support.appending(path: "Draws", directoryHint: .isDirectory)
        let works = draws.appending(path: "Arbeiten", directoryHint: .isDirectory)
        let manager = FileManager.default
        try? manager.createDirectory(at: works, withIntermediateDirectories: true)
        let earlier = draws.appending(path: "ohne-projekt.json")
        if manager.fileExists(atPath: earlier.path) {
            try? manager.moveItem(at: earlier, to: works.appending(path: "Ohne Projekt.json"))
        }
        return works
    }

    static func own() -> URL {
        AppFolders.support.appending(path: "Draws", directoryHint: .isDirectory).appending(path: "Eigene.json")
    }

    static func masters() -> URL {
        AppFolders.support.appending(path: "Draws", directoryHint: .isDirectory).appending(path: "Moodboard-Musterseiten.json")
    }
}
