import Foundation

public struct Board: Codable, Hashable, Sendable {
    public var room: String
    public var client: String
    public var footer: String
    public var number: String
    public var date: Date?
    public var pages: [BoardPage]
    public var collection: [BoardCollected]

    public init(room: String = "", client: String = "", footer: String = "", number: String = "", date: Date? = nil, pages: [BoardPage] = [],
                collection: [BoardCollected] = []) {
        self.room = room
        self.client = client
        self.footer = footer
        self.number = number
        self.date = date
        self.pages = pages
        self.collection = collection
    }

    enum CodingKeys: String, CodingKey {
        case room, client, footer, number, date, pages, collection
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        room = try values.decodeIfPresent(String.self, forKey: .room) ?? ""
        client = try values.decodeIfPresent(String.self, forKey: .client) ?? ""
        footer = try values.decodeIfPresent(String.self, forKey: .footer) ?? ""
        number = try values.decodeIfPresent(String.self, forKey: .number) ?? ""
        date = try values.decodeIfPresent(Date.self, forKey: .date)
        pages = try values.decodeIfPresent([BoardPage].self, forKey: .pages) ?? []
        collection = try values.decodeIfPresent([BoardCollected].self, forKey: .collection) ?? []
    }

    public var isEmpty: Bool { pages.isEmpty && collection.isEmpty && room.isEmpty && client.isEmpty }

    public var footerCode: String {
        let code = footer.trimmingCharacters(in: .whitespaces)
        return (code.isEmpty ? client : code).uppercased()
    }
}

public struct BoardPage: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var master: String
    public var heading: String
    public var topic: String
    public var columns: Int
    public var pieces: [BoardPiece]

    public init(id: String = UUID().uuidString, master: String = "", heading: String = "", topic: String = "", columns: Int = 0,
                pieces: [BoardPiece] = []) {
        self.id = id
        self.master = master
        self.heading = heading
        self.topic = topic
        self.columns = columns
        self.pieces = pieces
    }

    enum CodingKeys: String, CodingKey {
        case id, master, heading, topic, columns, pieces
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        master = try values.decodeIfPresent(String.self, forKey: .master) ?? ""
        heading = try values.decodeIfPresent(String.self, forKey: .heading) ?? ""
        topic = try values.decodeIfPresent(String.self, forKey: .topic) ?? ""
        columns = max(0, try values.decodeIfPresent(Int.self, forKey: .columns) ?? 0)
        pieces = try values.decodeIfPresent([BoardPiece].self, forKey: .pieces) ?? []
    }

    public var isCollage: Bool { columns == 0 }
}

public struct BoardPiece: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var path: String
    public var lines: [String]
    public var outline: Bool
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double?
    public var cropX: Double
    public var cropY: Double
    public var turn: Int
    public var mirrored: Bool
    public var order: Int
    public var source: String

    public init(id: String = UUID().uuidString, path: String, lines: [String] = [], outline: Bool = false, x: Double = 0, y: Double = 0,
                width: Double = 0.3, height: Double? = nil, cropX: Double = 0.5, cropY: Double = 0.5, turn: Int = 0, mirrored: Bool = false,
                order: Int = 0, source: String = "") {
        self.id = id
        self.path = path
        self.lines = lines
        self.outline = outline
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.cropX = cropX
        self.cropY = cropY
        self.turn = turn
        self.mirrored = mirrored
        self.order = order
        self.source = source
    }

    enum CodingKeys: String, CodingKey {
        case id, path, lines, outline, x, y, width, height, cropX, cropY, turn, mirrored, order, source
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        path = try values.decodeIfPresent(String.self, forKey: .path) ?? ""
        lines = try values.decodeIfPresent([String].self, forKey: .lines) ?? []
        outline = try values.decodeIfPresent(Bool.self, forKey: .outline) ?? false
        x = try values.decodeIfPresent(Double.self, forKey: .x) ?? 0
        y = try values.decodeIfPresent(Double.self, forKey: .y) ?? 0
        width = try values.decodeIfPresent(Double.self, forKey: .width) ?? 0.3
        height = try values.decodeIfPresent(Double.self, forKey: .height)
        cropX = try values.decodeIfPresent(Double.self, forKey: .cropX) ?? 0.5
        cropY = try values.decodeIfPresent(Double.self, forKey: .cropY) ?? 0.5
        turn = try values.decodeIfPresent(Int.self, forKey: .turn) ?? 0
        mirrored = try values.decodeIfPresent(Bool.self, forKey: .mirrored) ?? false
        order = try values.decodeIfPresent(Int.self, forKey: .order) ?? 0
        source = try values.decodeIfPresent(String.self, forKey: .source) ?? ""
    }

    public func line(_ index: Int) -> String {
        lines.indices.contains(index) ? lines[index] : ""
    }

    public var shownLines: [String] {
        lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { $0.uppercased() }
    }

    public var quarterTurned: Bool { QuarterTurn.isSideways(turn) }
}

public struct BoardCollected: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var path: String
    public var lines: [String]
    public var origin: String
    public var source: String

    public init(id: String = UUID().uuidString, path: String, lines: [String] = [], origin: String = "", source: String = "") {
        self.id = id
        self.path = path
        self.lines = lines
        self.origin = origin
        self.source = source
    }

    enum CodingKeys: String, CodingKey {
        case id, path, lines, origin, source
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        path = try values.decodeIfPresent(String.self, forKey: .path) ?? ""
        lines = try values.decodeIfPresent([String].self, forKey: .lines) ?? []
        origin = try values.decodeIfPresent(String.self, forKey: .origin) ?? ""
        source = try values.decodeIfPresent(String.self, forKey: .source) ?? ""
    }
}
