import Core
import Foundation

public struct StashSpace: Sendable, Equatable {
    public let id: String
    public let root: URL
    public let first: Dataset
    public let currentKey: String

    public init(id: String, root: URL, first: Dataset, currentKey: String) {
        self.id = id
        self.root = root
        self.first = first
        self.currentKey = currentKey
    }

    public static var diy: StashSpace {
        StashSpace(id: "stash", root: AppPaths.supportURL, first: .first, currentKey: Core.AppIdentity.datasetChoiceKey)
    }

    public static func area(id: String, title: String, mark: String, in folder: URL) -> StashSpace {
        StashSpace(id: id, root: folder.appendingPathComponent(id, isDirectory: true),
                   first: Dataset(id: "first", name: title, mark: mark, store: Core.AppIdentity.areaStore),
                   currentKey: Core.AppIdentity.datasetChoiceKey + "." + id)
    }

    public var isDIY: Bool { first.id == Dataset.first.id }

    public func folders(for dataset: Dataset) -> (images: URL, attachments: URL, profile: URL) {
        Self.folders(for: dataset, in: root)
    }

    public func store(for dataset: Dataset) -> URL { root.appendingPathComponent(dataset.store) }

    public var datasetsFile: URL { root.appendingPathComponent("datasets.json") }

    public var signalsFile: URL { root.appendingPathComponent("signals.json") }

    public var diagnostics: URL { Self.diagnostics(in: root) }

    public static func folders(for dataset: Dataset, in root: URL) -> (images: URL, attachments: URL, profile: URL) {
        (root.appendingPathComponent(dataset.images, isDirectory: true),
         root.appendingPathComponent(dataset.attachments, isDirectory: true),
         root.appendingPathComponent("Profile", isDirectory: true).appendingPathComponent(dataset.id + ".json"))
    }

    public static func sync(for dataset: Dataset, in root: URL) -> URL {
        root.appendingPathComponent("Abgleich", isDirectory: true).appendingPathComponent(dataset.id, isDirectory: true)
    }

    public static func diagnostics(in root: URL) -> URL {
        root.appendingPathComponent("Diagnostics", isDirectory: true).appendingPathComponent("journal.jsonl")
    }
}
