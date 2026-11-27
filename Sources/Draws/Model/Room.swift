import Core
import Foundation

public enum RoomKind: String, Codable, CaseIterable, Identifiable, Sendable, RawFallback {
    case none
    case photo
    case free

    public static let fallback = RoomKind.none

    public var id: String { rawValue }

    public var key: String { "draws.room." + rawValue }
}

public enum RoomMeasure: String, CaseIterable, Identifiable, Sendable {
    case width
    case depth
    case height

    public var id: String { rawValue }

    public var key: String { "draws.room.measure." + rawValue }
}

public struct Room: Codable, Hashable, Sendable {
    public var kind: RoomKind
    public var photo: String
    public var width: Int?
    public var depth: Int?
    public var height: Int?
    public var origin: [String: ValueOrigin] = [:]

    public init(kind: RoomKind = .none, photo: String = "", width: Int? = nil, depth: Int? = nil, height: Int? = nil) {
        self.kind = kind
        self.photo = photo
        self.width = width
        self.depth = depth
        self.height = height
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        kind = (try? values.decodeIfPresent(RoomKind.self, forKey: .kind)) ?? RoomKind.none
        photo = try values.decodeIfPresent(String.self, forKey: .photo) ?? ""
        width = try values.decodeIfPresent(Int.self, forKey: .width)
        depth = try values.decodeIfPresent(Int.self, forKey: .depth)
        height = try values.decodeIfPresent(Int.self, forKey: .height)
        origin = (try? values.decodeIfPresent([String: ValueOrigin].self, forKey: .origin)) ?? [:]
    }

    public subscript(measure: RoomMeasure) -> Int? {
        get {
            switch measure {
            case .width: width
            case .depth: depth
            case .height: height
            }
        }
        set {
            switch measure {
            case .width: width = newValue
            case .depth: depth = newValue
            case .height: height = newValue
            }
        }
    }

    public var sized: Bool { width != nil || depth != nil || height != nil }

    public func origin(of measure: RoomMeasure) -> ValueOrigin? {
        self[measure] == nil ? nil : origin[measure.rawValue]
    }
}
