import Foundation

public struct ActiveKnowledge: Sendable, Equatable {
    public let dataset: String
    public let packs: [PackKnowledge]

    public init(dataset: String, packs: [PackKnowledge]) {
        self.dataset = dataset
        self.packs = packs
    }
}

public struct PackKnowledge: Sendable, Equatable {
    public let pack: String
    public let title: String
    public let version: String
    public let text: String

    public init(pack: String, title: String, version: String, text: String) {
        self.pack = pack
        self.title = title
        self.version = version
        self.text = text
    }
}
