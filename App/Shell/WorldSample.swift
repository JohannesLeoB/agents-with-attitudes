import Foundation
import Hub
import Mail
import Project
import Stash

struct WorldSample: Decodable {
    struct Book: Decodable {
        let settle: Double
        let height: Double
        let scrollSteps: Int
        let wide: [String: Double]
        let states: [WorldSample]
    }

    struct Account: Decodable {
        let id: String
        let provider: String
        let title: String
        let account: String
        let state: String
        let hint: Hint?
        let unread: Int
    }

    struct FolderEntry: Decodable {
        let id: String
        let name: String
        let role: String
    }

    struct LabelFill: Decodable {
        let count: Int
        let patterns: [String]
    }

    struct Attachment: Decodable {
        let id: String
        let filename: String
        let mimeType: String
        let sizeBytes: Int
    }

    struct Body: Decodable {
        let text: String?
        let html: String?
        let unsubscribe: ListUnsubscribe?
    }

    struct Message: Decodable {
        let id: String
        let threadID: String?
        let subject: String
        let from: String
        let fromRaw: String
        let toRaw: String?
        let ccRaw: String?
        let snippet: String
        let receivedAt: Date?
        let flags: [String]
        let attachmentCount: Int?
        let attachments: [Attachment]?
        let body: Body?
        let hidden: Bool?
    }

    struct Fill: Decodable {
        let count: Int
        let from: [String]
        let seconds: Int
    }

    struct Queued: Decodable {
        let connector: String
        let state: String
        let at: Date?
        let hint: Hint?
        let subject: String
        let to: String

        private enum CodingKeys: String, CodingKey {
            case state, at, hint, subject, to
            case connector = "inlet"
        }
    }

    struct Card: Decodable {
        let message: String
        let pin: Bool
        let quotes: Bool?
        let recipients: Bool?
    }

    struct Person: Decodable {
        let name: String
        let address: String
    }

    struct DraftFile: Decodable {
        let filename: String
        let sizeBytes: Int
    }

    struct DraftEntry: Decodable {
        let from: Person?
        let to: String?
        let cc: String?
        let subject: String
        let body: String
        let attachments: [DraftFile]
        let failure: Hint?
    }

    struct Mail: Decodable {
        let selected: String?
        let folder: String?
        let labels: Bool
        let accounts: [Account]
        let folders: [FolderEntry]
        let labelFill: LabelFill?
        let outbox: [Queued]
        let unsaved: Int
        let drafts: Int
        let messages: [Message]
        let fill: Fill?
        let lastSync: Date?
        let progress: [Int]?
        let failure: Hint?
        let cards: [Card]
        let compose: [DraftEntry]
    }

    struct Profile: Decodable {
        let name: String
        let role: String
        let code: String
        let phone: String
        let birthdays: Bool
    }

    struct Connection: Decodable {
        let id: String
        let provider: String
        let title: String
        let account: String
        let state: String
        let hint: Hint?
        let capabilities: [String]?
        let probed: Date?
        let progress: [Int]?
        let report: [ReportEntry]?
        let keys: [String: String]?
        let held: [String]?
        let lastSync: Date?
        let cadence: String?
    }

    struct Link: Decodable {
        let spaceName: String
        let tableName: String
        let cadence: String
        let autoApply: Bool
    }

    struct Dataset: Decodable {
        let name: String
        let mark: String
        let packs: [String]
        let link: Link?
    }

    struct Area: Decodable {
        let title: String
        let mark: String
        let datasets: [Dataset]
    }

    struct Branch: Decodable {
        let name: String
        let children: [Branch]

        var folder: SchemeFolder { SchemeFolder(name: name, children: children.map(\.folder)) }
    }

    struct FolderPlan: Decodable {
        let root: [String]?
        let rootPattern: String
        let factsFile: String
        let leadFolder: String
        let folders: [Branch]
        let roles: [String: String]

        var scheme: FolderScheme {
            FolderScheme(rootPattern: rootPattern, folders: folders.map(\.folder), roles: roles, factsFile: factsFile, leadFolder: leadFolder)
        }
    }

    struct Settings: Decodable {
        let profile: Profile
        let company: [String: String]
        let connections: [Connection]
        let areas: [Area]
        let folder: FolderPlan
    }

    let name: String
    let file: String
    let now: Date
    let mail: Mail
    let settings: Settings

    static let worstName = "parts_sheet_worst"

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func load(_ bundle: Bundle = .main) throws -> Book {
        guard let url = bundle.url(forResource: worstName, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try decoder().decode(Book.self, from: Data(contentsOf: url))
    }

    static func demo(_ bundle: Bundle = .main) throws -> WorldSample {
        guard let url = bundle.url(forResource: "parts_sheet", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try decoder().decode(Demo.self, from: Data(contentsOf: url)).world
    }

    private struct Demo: Decodable {
        let world: WorldSample
    }
}

extension WorldSample.Message {
    var summary: MessageSummary {
        MessageSummary(id: id, threadID: threadID ?? "", subject: subject, from: from, fromRaw: fromRaw, toRaw: toRaw ?? "",
                       ccRaw: ccRaw ?? "", snippet: snippet, receivedAt: receivedAt, flags: Set(flags.compactMap(Flag.init(rawValue:))),
                       attachmentCount: attachmentCount ?? attachments?.count ?? 0,
                       attachments: (attachments ?? []).map { AttachmentInfo(id: $0.id, filename: $0.filename, mimeType: $0.mimeType, sizeBytes: $0.sizeBytes) })
    }
}

extension WorldSample {
    static func state(_ name: String, hint: Hint?, probed: Date? = nil) -> ConnectorState {
        switch name {
        case "connecting": .connecting
        case "working": .working
        case "failed": .failed(hint ?? Hint(text: "hub.hint.provider.transient"))
        case "keychainUnreadable": .keychainUnreadable
        case "created": .created
        default: .connected(probed: probed ?? .distantPast)
        }
    }
}
