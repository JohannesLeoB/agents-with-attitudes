import Foundation

public struct SourceChoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct SourceSheet: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let views: [SourceChoice]
    public let fieldCount: Int

    public init(id: String, name: String, views: [SourceChoice] = [], fieldCount: Int = 0) {
        self.id = id
        self.name = name
        self.views = views
        self.fieldCount = fieldCount
    }
}

public struct SourceFile: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let remote: URL
    public let type: String

    public init(id: String, name: String, remote: URL, type: String) {
        self.id = id
        self.name = name
        self.remote = remote
        self.type = type
    }

    public var isImage: Bool {
        type.lowercased().hasPrefix("image/") || SourceEngine.imageKinds.contains((name as NSString).pathExtension.lowercased())
    }
}

public struct SourceFetch: Equatable, Sendable {
    public let files: [String: URL]
    public let skipped: [String]

    public init(files: [String: URL] = [:], skipped: [String] = []) {
        self.files = files
        self.skipped = skipped
    }
}

public struct SourcePull: Equatable, Sendable {
    public let table: SourceTable
    public let files: [String: SourceFile]
    public let fetched: Date
    public let complete: Bool

    public init(table: SourceTable, files: [String: SourceFile] = [:], fetched: Date = Date(), complete: Bool) {
        self.table = table
        self.files = files
        self.fetched = fetched
        self.complete = complete
    }
}
