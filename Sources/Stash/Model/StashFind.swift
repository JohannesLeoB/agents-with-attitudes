import Foundation

public struct StashFind: Identifiable, Sendable {
    public let dataset: String
    public let datasetName: String
    public let position: Int?
    public let file: MediaFile?
    public let title: String
    public let meta: String
    public let line: String

    public var id: String { dataset + "/" + (file?.id ?? position.map(String.init) ?? "") }

    public init(dataset: String, datasetName: String, position: Int? = nil, file: MediaFile? = nil, title: String, meta: String, line: String) {
        self.dataset = dataset
        self.datasetName = datasetName
        self.position = position
        self.file = file
        self.title = title
        self.meta = meta
        self.line = line
    }
}
