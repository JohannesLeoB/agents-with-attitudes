import Design
import Foundation

struct AreaGroup: Sendable, Decodable, Equatable {
    let id: String
    let titleKey: String
    let areas: [AreaEntry]
}

public struct AreaDirectory: Sendable, Decodable, Equatable {
    let groups: [AreaGroup]

    public init(data: Data) throws {
        self = try JSONDecoder().decode(AreaDirectory.self, from: data)
    }

    init(groups: [AreaGroup]) {
        self.groups = groups
    }

    public var areas: [AreaEntry] { groups.flatMap(\.areas) }

    var first: AreaEntry? { areas.first }

    func area(_ id: String) -> AreaEntry? {
        areas.first { $0.id == id }
    }

    public func entries(kind: String) -> [AreaEntry] {
        areas.filter { $0.kind == kind }
    }

    public func adding(_ records: [AreaRecord]) -> AreaDirectory {
        records.reduce(self) { $0.adding($1) }
    }

    private func adding(_ record: AreaRecord) -> AreaDirectory {
        if area(record.id) != nil {
            return AreaDirectory(groups: groups.map { group in
                AreaGroup(id: group.id, titleKey: group.titleKey, areas: group.areas.map { $0.id == record.id ? $0.titled(record.title) : $0 })
            })
        }
        guard let template = entries(kind: record.kind).first else { return self }
        let entry = AreaEntry(id: record.id, titleKey: template.titleKey, lanes: template.lanes, kind: record.kind, title: record.title)
        return AreaDirectory(groups: groups.map { group in
            guard group.areas.contains(where: { $0.id == template.id }),
                  let last = group.areas.lastIndex(where: { $0.kind == record.kind }) else { return group }
            var areas = group.areas
            areas.insert(entry, at: last + 1)
            return AreaGroup(id: group.id, titleKey: group.titleKey, areas: areas)
        })
    }

    func rows(matching query: String, title: (String) -> String) -> [(group: AreaGroup, areas: [AreaEntry])] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return groups.compactMap { group in
            let members = group.areas.filter { entry in
                needle.isEmpty || entry.label(title).lowercased().contains(needle) || title(group.titleKey).lowercased().contains(needle)
            }
            return members.isEmpty ? nil : (group, members)
        }
    }

    func menu(matching query: String, title: (String) -> String) -> [AreaMenuLine] {
        var lines: [AreaMenuLine] = []
        var hit = 0
        for row in rows(matching: query, title: title) {
            if !lines.isEmpty { lines.append(.separator(lines.count)) }
            for entry in row.areas {
                lines.append(.entry(entry, hit))
                hit += 1
            }
        }
        return lines
    }
}

public enum AreaMenuLine: Sendable, Equatable, Identifiable {
    case separator(Int)
    case entry(AreaEntry, Int)

    public var id: String {
        switch self {
        case .separator(let line): "separator." + String(line)
        case .entry(let entry, _): entry.id
        }
    }

    public var entry: AreaEntry? {
        if case .entry(let entry, _) = self { entry } else { nil }
    }
}

public struct AreaLanes: Sendable, Decodable, Equatable {
    public let leadingKey: String?
    public let trailingKey: String?

    public init(leadingKey: String? = nil, trailingKey: String? = nil) {
        self.leadingKey = leadingKey
        self.trailingKey = trailingKey
    }
}

public struct AreaEntry: Sendable, Decodable, Equatable {
    public let id: String
    public let titleKey: String
    public let lanes: AreaLanes
    public let kind: String?
    public let title: String?

    public init(id: String, titleKey: String, lanes: AreaLanes, kind: String? = nil, title: String? = nil) {
        self.id = id
        self.titleKey = titleKey
        self.lanes = lanes
        self.kind = kind
        self.title = title
    }

    public func label(_ localize: (String) -> String) -> String {
        title ?? localize(titleKey)
    }

    func titled(_ next: String) -> AreaEntry {
        AreaEntry(id: id, titleKey: titleKey, lanes: lanes, kind: kind, title: next)
    }
}

public enum Icon: String, CaseIterable, Sendable {
    case search, filter, compose, inbox, flag, sent, allMail, archive, junk, trash
    case reply, replyAll, forward, fan, send, stop, close, pin, more, grid, print
    case export, attach, folder, person, personAdd, people, bold, italic, underline, list
    case numbered, link, unlink, textSize, save, expand, shrink, minus, check, docText, chevron
    case lock, envelope, doc, alert, tick, building, plug, system, contrast, key
    case tag, plus, gridS, gridL, clock
    case survey, sketch, configurator, board, plan, compare, render, eye, eyeOff
    case select, line, measure, symbol, text
    case copy, retry, thumbUp, thumbDown, previous, next
    case cpu, bolt, lightbulb, tools, drop, box, checkCircle, plusMinus, question, belowLine, hammer, cart, sync, openLink, basket, swap

    var data: String {
        switch self {
        case .search: "M7 12.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM11 11l3.5 3.5"
        case .filter: "M2.5 3.5h11l-4.25 5v4.5l-2.5-1.25V8.5Z"
        case .compose: "M11 2.5l2.5 2.5L6 12.5H3.5V10ZM9.5 4l2.5 2.5"
        case .inbox: "M2.5 9.5l1.5-6h8l1.5 6v3.5h-11ZM2.5 9.5h3l1 1.5h3l1-1.5h3"
        case .flag: "M4 14V2.5M4 3h7.5l-1.5 2.75L11.5 8.5H4"
        case .sent: "M14 2L7 9M14 2l-4.5 12-2.5-5-5-2.5Z"
        case .allMail: "M2.5 6.5h11v6h-11ZM4 4.5h8M5.5 2.5h5"
        case .archive: "M2.5 3.5h11v3h-11ZM3.5 6.5v6h9v-6M6.5 9h3"
        case .junk: "M5.5 2.5h5l3 3v5l-3 3h-5l-3-3v-5ZM8 5.5v3M8 10.75v.5"
        case .trash: "M3 4.5h10M6.5 4.5V3h3v1.5M4.5 4.5l.7 9h5.6l.7-9"
        case .reply: "M6.5 4L2.5 8l4 4M2.5 8h7a4 4 0 0 1 4 4v.5"
        case .replyAll: "M9 4L5 8l4 4M5 8h4.5a4 4 0 0 1 4 4v.5M5.5 4l-4 4 4 4"
        case .forward: "M9.5 4l4 4-4 4M13.5 8h-7a4 4 0 0 0-4 4v.5"
        case .fan: "M4.5 5.5h7v8h-7ZM5.5 3.5h5M6.5 1.5h3"
        case .send: "M8 13V3.5M4 7.5l4-4 4 4"
        case .stop: "M5 5h6v6H5Z"
        case .close: "M4.5 4.5l7 7M11.5 4.5l-7 7"
        case .pin: "M8 10.5V14.5M5 10.5h6M5.75 10.5l.75-5h3l.75 5M6 2.5h4"
        case .more: "M5 8a1 1 0 1 1-2 0 1 1 0 0 1 2 0ZM9 8a1 1 0 1 1-2 0 1 1 0 0 1 2 0ZM13 8a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z"
        case .grid: "M2.5 2.5h4.5v4.5h-4.5ZM9 2.5h4.5v4.5H9ZM2.5 9h4.5v4.5h-4.5ZM9 9h4.5v4.5H9Z"
        case .print: "M4.5 5.5v-3h7v3M4.5 11.5h-2v-5h11v5h-2M4.5 9h7v4.5h-7Z"
        case .export: "M8 2.5V10M4.5 6.5L8 10l3.5-3.5M3 13h10"
        case .attach: "M12.5 7.5l-4.75 4.75a3 3 0 0 1-4.25-4.25L8.5 3a2 2 0 0 1 2.83 2.83L6.5 10.66a1 1 0 0 1-1.41-1.41L9.5 4.83"
        case .folder: "M2.5 4.5h4l1.5 1.5h5.5v6.5h-11Z"
        case .person: "M8 7.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5ZM3 13.5c.5-2.75 2.5-4 5-4s4.5 1.25 5 4"
        case .personAdd: "M6.5 7.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5ZM2 13.5c.5-2.5 2.25-3.75 4.5-3.75s4 1.25 4.5 3.75M12.5 4.5v4M10.5 6.5h4"
        case .people: "M6 7a2 2 0 1 0 0-4 2 2 0 0 0 0 4ZM2.5 12.5c.4-2 1.75-3 3.5-3s3.1 1 3.5 3M10.5 7a2 2 0 1 0 0-4M11.5 9.6c1.2.3 2 1.2 2.25 2.9"
        case .bold: "M5 3h3.5a2.5 2.5 0 0 1 0 5H5ZM5 8h4a2.5 2.5 0 0 1 0 5H5Z"
        case .italic: "M7 3h5M4 13h5M10 3L6 13"
        case .underline: "M4.5 2.5v5a3.5 3.5 0 0 0 7 0v-5M3.5 13.5h9"
        case .list: "M6 4.5h7.5M6 8h7.5M6 11.5h7.5M2.5 4.5h1M2.5 8h1M2.5 11.5h1"
        case .numbered: "M6.5 4.5h7M6.5 8h7M6.5 11.5h7M2.5 3.5l1-.5v3"
        case .link: "M7 9a2.5 2.5 0 0 0 3.5 0l2-2A2.5 2.5 0 0 0 9 3.5l-.7.7M9 7a2.5 2.5 0 0 0-3.5 0l-2 2A2.5 2.5 0 0 0 7 12.5l.7-.7"
        case .unlink: "M7 9a2.5 2.5 0 0 0 3.5 0l2-2A2.5 2.5 0 0 0 9 3.5l-.7.7M9 7a2.5 2.5 0 0 0-3.5 0l-2 2A2.5 2.5 0 0 0 7 12.5l.7-.7M2.5 2.5l11 11"
        case .textSize: "M2 12.5l3-8 3 8M3 10h4M10.5 12.5V9.5a1.75 1.75 0 0 1 3.5 0v3M10.5 11h3.5"
        case .save: "M8 2.5v7M5 6.5l3 3 3-3M2.5 10.5v3h11v-3"
        case .expand: "M9.5 2.5h4v4M6.5 13.5h-4v-4M13.5 2.5L9 7M2.5 13.5L7 9"
        case .shrink: "M13.5 2.5L10 6M10 3v3h3M2.5 13.5L6 10M6 13v-3H3"
        case .minus: "M4 8h8"
        case .check: "M3.5 8.5l3 3 6-7"
        case .docText: "M4 2h5l3 3v9H4ZM9 2v3h3M6.5 8h3M6.5 10.5h3"
        case .chevron: "M4.5 6.5L8 10l3.5-3.5"
        case .previous: "M9.5 4.5L6 8l3.5 3.5"
        case .next: "M6.5 4.5L10 8l-3.5 3.5"
        case .lock: "M4.5 7.5h7v6h-7ZM6 7.5V5.5a2 2 0 0 1 4 0v2"
        case .envelope: "M2.5 4h11v8h-11ZM2.5 4.5L8 9l5.5-4.5"
        case .doc: "M4 2h5l3 3v9H4ZM9 2v3h3"
        case .alert: "M8 2.5l6 11H2ZM8 6.5v3M8 11.5v.25"
        case .tick: "M3 8.5l3.2 3.2L13 4.8"
        case .building: "M3.5 13.5V2.5h6v11M9.5 6.5h3v7M2.5 13.5h11M5.5 5h2M5.5 8h2M5.5 11h2"
        case .plug: "M5.5 2.5v3M10.5 2.5v3M4 5.5h8v2.5a4 4 0 0 1-8 0ZM8 12v1.5"
        case .system: "M8 10a2 2 0 1 0 0-4 2 2 0 0 0 0 4ZM8 1.5v2M8 12.5v2M1.5 8h2M12.5 8h2M3.4 3.4l1.4 1.4M11.2 11.2l1.4 1.4M3.4 12.6l1.4-1.4M11.2 4.8l1.4-1.4"
        case .contrast: "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM8 2.5v11"
        case .key: "M5.5 10.5a3 3 0 1 0 0-6 3 3 0 0 0 0 6ZM8.5 7.5h5v2M11.5 7.5v2"
        case .tag: "M2.5 2.5h5.5l5.5 5.5-5.5 5.5-5.5-5.5ZM5.5 5.25v.5"
        case .plus: "M8 3v10M3 8h10"
        case .gridS: "M2.5 2.5h3v3h-3ZM6.5 2.5h3v3h-3ZM10.5 2.5h3v3h-3ZM2.5 6.5h3v3h-3ZM6.5 6.5h3v3h-3ZM10.5 6.5h3v3h-3ZM2.5 10.5h3v3h-3ZM6.5 10.5h3v3h-3ZM10.5 10.5h3v3h-3Z"
        case .gridL: "M2.5 2.5h11v11h-11Z"
        case .clock: "M8 2.5a5.5 5.5 0 1 1 0 11 5.5 5.5 0 0 1 0-11ZM8 5v3.2l2.2 1.3"
        case .survey: "M2 11l9-9 3 3-9 9H2v-3ZM5 8l1.5 1.5M7 6l1.5 1.5M9 4l1.5 1.5"
        case .sketch: "M11 2.5l2.5 2.5L5 13.5H2.5V11Z"
        case .configurator: "M2 4h12v8H2ZM6 4v8M10 4v8"
        case .board: "M2.5 2.5h5v5h-5ZM8.5 2.5h5v3h-5ZM8.5 6.5h5v7h-5ZM2.5 8.5h5v5h-5Z"
        case .plan: "M3 2h10v12H3ZM3 11h10M9 11v3"
        case .compare: "M2 3h5v10H2ZM9 3h5v10H9Z"
        case .render: "M8 2l1.5 4.5L14 8l-4.5 1.5L8 14l-1.5-4.5L2 8l4.5-1.5Z"
        case .eye: "M1.5 8s2.5-4.5 6.5-4.5S14.5 8 14.5 8 12 12.5 8 12.5 1.5 8 1.5 8ZM8 6.2a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 0 0 0-3.6Z"
        case .eyeOff: "M2 2l12 12M6.5 4C7 3.8 7.5 3.5 8 3.5c4 0 6.5 4.5 6.5 4.5s-.7 1.3-2 2.5M4 5.5C2.4 6.7 1.5 8 1.5 8S4 12.5 8 12.5c1 0 2-.3 2.8-.7"
        case .select: "M3 2l9 5-4 1.5L6.5 13Z"
        case .line: "M3 13L13 3"
        case .measure: "M2 8h12M2 5v6M14 5v6"
        case .symbol: "M8 3a5 5 0 1 0 0 10A5 5 0 0 0 8 3ZM8 6v4M6 8h4"
        case .text: "M3 3h10M8 3v10"
        case .copy: "M5.5 5.5h8v8h-8ZM10.5 5.5v-3h-8v8h3"
        case .retry: "M13 8a5 5 0 1 1-1.46-3.54M13.5 2.5v3h-3"
        case .thumbUp: "M5 7v6.5H2.5V7ZM5 7l2.5-4.5c1.1 0 1.8.8 1.6 1.9L8.75 6.5h3.6a1.3 1.3 0 0 1 1.25 1.6l-1.2 4.4a1.4 1.4 0 0 1-1.35 1H5"
        case .thumbDown: "M5 9V2.5H2.5V9ZM5 9l2.5 4.5c1.1 0 1.8-.8 1.6-1.9L8.75 9.5h3.6a1.3 1.3 0 0 0 1.25-1.6l-1.2-4.4a1.4 1.4 0 0 0-1.35-1H5"
        case .cpu: "M5 5h6v6H5ZM7 2.5V5M9 2.5V5M7 11v2.5M9 11v2.5M2.5 7H5M2.5 9H5M11 7h2.5M11 9h2.5"
        case .bolt: "M9 2L4 9h4l-1 5 5-7H8Z"
        case .lightbulb: "M8 2.5a4 4 0 0 0-2 7.5v1.5h4V10a4 4 0 0 0-2-7.5ZM6.5 13.5h3"
        case .tools: "M10.5 2.5a3 3 0 0 0-2.8 4L2.5 11.7l1.8 1.8L9.5 8.3a3 3 0 0 0 4-2.8l-2 2-2-1 .5-2.5Z"
        case .drop: "M8 2.5C6 5.5 4.5 7.2 4.5 9.5a3.5 3.5 0 0 0 7 0C11.5 7.2 10 5.5 8 2.5Z"
        case .box: "M2.5 5L8 2.5 13.5 5v6L8 13.5 2.5 11ZM2.5 5L8 7.5 13.5 5M8 7.5v6"
        case .checkCircle: "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM5.5 8l1.8 1.8L10.8 6"
        case .plusMinus: "M5 3v6M2 6h6M9.5 12h5"
        case .question: "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM6.5 6.5a1.5 1.5 0 1 1 2.2 1.3c-.5.3-.7.6-.7 1.2M8 11.5v.25"
        case .belowLine: "M8 2.5v8M4.5 7L8 10.5 11.5 7M3 13.5h10"
        case .hammer: "M9 3.5l3.5 3.5-1.5 1.5-1-1L5 12.5 3.5 11l4.5-5-1-1Z"
        case .cart: "M2 3h2l1.5 7h6.5l1.5-5H5M6.5 13.2v.3M11.5 13.2v.3"
        case .sync: "M13 6.5A5 5 0 0 0 4 5M3 2.5V5h2.5M3 9.5A5 5 0 0 0 12 11M13 13.5V11h-2.5"
        case .openLink: "M9.5 2.5h4v4M13.5 2.5L8 8M12 9.5v3h-9v-9h3"
        case .basket: "M2.5 6.5h11l-1.2 6.5H3.7ZM5.5 6.5L8 2.5l2.5 4M6.5 9v2.5M9.5 9v2.5"
        case .swap: "M3 5.5h10M10.5 3L13 5.5 10.5 8M13 10.5H3M5.5 8L3 10.5 5.5 13"
        }
    }

    public var path: IconPath { Self.paths[self] ?? IconPath(segments: []) }

    private static let paths: [Icon: IconPath] = Dictionary(uniqueKeysWithValues: allCases.map { ($0, IconPath(data: $0.data)) })
}

public struct IconPath: Equatable, Sendable {
    public enum Segment: Equatable, Sendable {
        case move(x: Double, y: Double)
        case line(x: Double, y: Double)
        case cubic(c1x: Double, c1y: Double, c2x: Double, c2y: Double, x: Double, y: Double)
        case close
    }

    public let segments: [Segment]

    init(segments: [Segment]) {
        self.segments = segments
    }

    public init(data: String) {
        segments = IconEngine.segments(data: data)
    }
}

public enum MarkFace: Equatable, Sendable {
    case text(String)
    case icon(Icon)
    case path(IconPath)
    case logo(ConnectorLogo)
}
