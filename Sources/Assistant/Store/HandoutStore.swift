import Core
import Foundation

public struct HandoutStore: Sendable {
    public static let room = "Ausgang"
    static let fileExtension = "md"

    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func save(_ handout: Handout) -> HandoutSave {
        let data = Data(handout.text.utf8)
        let stem = Self.stem(handout)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            Log.failure("HandoutFolder", detail: String(describing: error))
            return .failed
        }
        var copy = 1
        while true {
            let name = copy == 1 ? "\(stem).\(Self.fileExtension)" : "\(stem)-\(copy).\(Self.fileExtension)"
            let url = folder.appendingPathComponent(name, isDirectory: false)
            do {
                try data.write(to: url, options: .withoutOverwriting)
                return .saved(name)
            } catch CocoaError.fileWriteFileExists {
                if (try? Data(contentsOf: url)) == data { return .kept(name) }
                copy += 1
            } catch {
                Log.failure("HandoutUnsaved", detail: String(describing: error))
                return .failed
            }
        }
    }

    static func stem(_ handout: Handout) -> String {
        let parts = [handout.pack, handout.order].map(clean).filter { $0.isEmpty == false }
        return parts.isEmpty ? "anleitung" : parts.joined(separator: "-")
    }

    static func clean(_ part: String) -> String {
        let mapped = part.unicodeScalars.map { scalar -> Character in
            CharacterSet(charactersIn: "/\\:").contains(scalar) || CharacterSet.whitespacesAndNewlines.contains(scalar)
                || CharacterSet.controlCharacters.contains(scalar) ? "-" : Character(scalar)
        }
        return String(String(mapped).drop { $0 == "." || $0 == "-" })
    }
}
