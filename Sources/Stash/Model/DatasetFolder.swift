import Foundation

public struct DatasetFolder: Codable, Equatable, Sendable {
    public static let sidecarDefault = "medien.json"

    public var bookmark: Data
    public var path: String
    public var sidecar: String

    public init(bookmark: Data, path: String, sidecar: String = Self.sidecarDefault) {
        self.bookmark = bookmark
        self.path = path
        self.sidecar = sidecar
    }

    public enum CodingKeys: String, CodingKey {
        case bookmark, path, sidecar
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        bookmark = try fields.decode(Data.self, forKey: .bookmark)
        path = (try? fields.decodeIfPresent(String.self, forKey: .path)) ?? ""
        let sidecar = (try? fields.decodeIfPresent(String.self, forKey: .sidecar)) ?? ""
        self.sidecar = sidecar.isEmpty ? Self.sidecarDefault : sidecar
    }

    public var name: String { URL(fileURLWithPath: path).lastPathComponent }
}
