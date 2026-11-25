import Assistant
import Foundation

struct AcceptanceScenario: Decodable {
    struct Window: Decodable {
        let width: Double
        let height: Double
    }

    struct Expectation: Decodable {
        let check: String
        let title: String?
        let equals: Value?
        let sequence: [String]?
    }

    struct Step: Decodable {
        let title: String
        let about: String?
        let action: String
        let text: String?
        let area: String?
        let lane: String?
        let feedback: String?
        let seconds: Double?
        let expect: [Expectation]?
        let roles: [String: String]?

        enum CodingKeys: String, CodingKey {
            case title, about, action = "do", text, area, lane, feedback, seconds, expect, roles
        }
    }

    struct Value: Decodable, CustomStringConvertible {
        let description: String

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let flag = try? container.decode(Bool.self) {
                description = flag ? Acceptance.yes : Acceptance.no
            } else if let number = try? container.decode(Int.self) {
                description = String(number)
            } else if let number = try? container.decode(Double.self) {
                description = String(number)
            } else {
                description = try container.decode(String.self)
            }
        }
    }

    let title: String
    let about: String?
    let world: String
    let window: Window
    let scale: Double
    let settle: Double
    let timeout: Double
    let themes: [String]
    let files: [String: String]?
    let replay: [ReplayTurn]?
    let steps: [Step]

    static func load(_ url: URL) throws -> AcceptanceScenario {
        try WorldSample.decoder().decode(AcceptanceScenario.self, from: Data(contentsOf: url))
    }

    func sample(beside url: URL) throws -> WorldSample {
        let file = url.deletingLastPathComponent().appendingPathComponent(world)
        return try WorldSample.decoder().decode(WorldSample.self, from: Data(contentsOf: file))
    }
}

struct AcceptanceCheck: Encodable {
    let check: String
    let title: String
    let expected: String
    let actual: String
    let pass: Bool
}

struct AcceptanceShot: Encodable {
    let theme: String
    let file: String
}

struct AcceptanceStep: Encodable {
    let title: String
    let about: String
    let photos: [AcceptanceShot]
    let checks: [AcceptanceCheck]
    let failure: String?

    var pass: Bool { failure == nil && checks.allSatisfy(\.pass) }

    enum CodingKeys: String, CodingKey {
        case title, about, photos, checks, failure, pass
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(about, forKey: .about)
        try container.encode(photos, forKey: .photos)
        try container.encode(checks, forKey: .checks)
        try container.encodeIfPresent(failure, forKey: .failure)
        try container.encode(pass, forKey: .pass)
    }
}

struct AcceptanceReport: Encodable {
    let title: String
    let about: String
    let build: String
    let language: String
    let window: String
    let pass: Bool
    let network: [String]
    let replay: [String: Int]
    let steps: [AcceptanceStep]
}
