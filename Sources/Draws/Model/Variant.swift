import Core
import Foundation

public enum Stage: String, Codable, CaseIterable, Sendable, Identifiable, RawFallback {
    case planning
    case proof
    case final

    public static let fallback = Stage.planning

    public var id: String { rawValue }

    public var key: String { "draws.stage." + rawValue }
}

public struct Variant: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var letter: String
    public var stage: Stage
    public var zones: [Zone]
    public var materials: [String: String]
    public var plinthLikeFront: Bool
    public var room: Room
    public var sketch: Sketch
    public var board: Board

    public init(id: String = UUID().uuidString, letter: String, stage: Stage = .planning, zones: [Zone] = [],
                materials: [String: String] = [:], plinthLikeFront: Bool = true, room: Room = Room(), sketch: Sketch = Sketch(),
                board: Board = Board()) {
        self.id = id
        self.letter = letter
        self.stage = stage
        self.zones = zones.isEmpty ? [Zone()] : zones
        self.materials = materials
        self.plinthLikeFront = plinthLikeFront
        self.room = room
        self.sketch = sketch
        self.board = board
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let earlier = try decoder.container(keyedBy: EarlierKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        letter = try values.decode(String.self, forKey: .letter)
        stage = (try? values.decodeIfPresent(Stage.self, forKey: .stage)) ?? .planning
        let zones = try values.decodeIfPresent([Zone].self, forKey: .zones) ?? []
        self.zones = zones.isEmpty ? [Zone(segments: try earlier.decodeIfPresent(String.self, forKey: .segments) ?? "")] : zones
        materials = try values.decodeIfPresent([String: String].self, forKey: .materials) ?? [:]
        plinthLikeFront = try values.decodeIfPresent(Bool.self, forKey: .plinthLikeFront) ?? true
        room = try values.decodeIfPresent(Room.self, forKey: .room) ?? Room()
        sketch = try values.decodeIfPresent(Sketch.self, forKey: .sketch) ?? Sketch()
        board = try values.decodeIfPresent(Board.self, forKey: .board) ?? Board()
    }

    private enum EarlierKeys: String, CodingKey {
        case segments
    }

    public var segments: [Segment] { zones.flatMap(\.parsed) }

    public var total: Int { zones.map(\.total).reduce(0, +) }

    public func material(_ part: MaterialPart) -> String? {
        let source = part == .plinth && plinthLikeFront ? MaterialPart.front : part
        return materials[source.rawValue].flatMap { $0.isEmpty ? nil : $0 }
    }

    public func copy(as letter: String) -> Variant {
        Variant(letter: letter, stage: stage, zones: zones.map { $0.duplicate() }, materials: materials,
                plinthLikeFront: plinthLikeFront, room: room, sketch: sketch, board: board)
    }
}
