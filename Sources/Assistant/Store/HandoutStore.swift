import Core
import Foundation

public struct HandoutStore: Sendable {
    public static let room = EarthFolderStore.outbox
    static let fileExtension = "md"

    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func save(_ handout: Handout) -> HandoutSave {
        let name = Self.clean(handout.pack) + "-" + Self.clean(handout.order) + "." + Self.fileExtension
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(handout.text.utf8).write(to: folder.appendingPathComponent(name, isDirectory: false), options: .withoutOverwriting)
            return .saved(name)
        } catch CocoaError.fileWriteFileExists {
            return .kept(name)
        } catch {
            Log.failure("HandoutUnsaved", detail: String(describing: error))
            return .failed
        }
    }

    static func clean(_ part: String) -> String {
        String(part.map { "/:".contains($0) ? "-" : $0 })
    }
}
