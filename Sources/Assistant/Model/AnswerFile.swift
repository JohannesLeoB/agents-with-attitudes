import Foundation

public struct AnswerFile: Codable, Sendable, Equatable, Hashable, Identifiable {
    public enum Place: Codable, Sendable, Equatable, Hashable {
        case earth(String)
        case attachment(AttachmentRef)
        case saved(String)
    }

    public let name: String
    public let place: Place
    public let lines: ClosedRange<Int>?
    private let reading: Bool?

    init(name: String, place: Place, lines: ClosedRange<Int>? = nil, consulted: Bool = false) {
        self.name = name
        self.place = place
        self.lines = lines
        self.reading = consulted ? true : nil
    }

    public var consulted: Bool { reading ?? false }

    public var id: String {
        switch place {
        case .earth(let path): "earth:" + path
        case .attachment(let ref): "attachment:" + ref.relativePath
        case .saved(let path): "saved:" + path
        }
    }
}
