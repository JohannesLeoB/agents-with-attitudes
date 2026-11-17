import Foundation

public struct FolderScheme: Codable, Equatable, Sendable {
    public static let factsFileDefault = "projekt.json"
    public static let leadFolderDefault = "_LEADS"

    public var rootPattern: String
    public var folders: [SchemeFolder]
    public var roles: [String: String]
    public var factsFile: String
    public var leadFolder: String

    public init(rootPattern: String, folders: [SchemeFolder], roles: [String: String], factsFile: String = Self.factsFileDefault,
                leadFolder: String = Self.leadFolderDefault) {
        self.rootPattern = rootPattern
        self.folders = folders
        self.roles = roles
        self.factsFile = factsFile
        self.leadFolder = leadFolder
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        rootPattern = try values.decodeIfPresent(String.self, forKey: .rootPattern) ?? ""
        folders = try values.decodeIfPresent([SchemeFolder].self, forKey: .folders) ?? []
        roles = try values.decodeIfPresent([String: String].self, forKey: .roles) ?? [:]
        factsFile = try values.decodeIfPresent(String.self, forKey: .factsFile) ?? Self.factsFileDefault
        leadFolder = try values.decodeIfPresent(String.self, forKey: .leadFolder) ?? Self.leadFolderDefault
    }

    public static let empty = FolderScheme(rootPattern: "", folders: [], roles: [:])

    public func path(for role: ProjectRole) -> String? {
        roles[role.rawValue].flatMap { $0.isEmpty ? nil : $0 }
    }

    public var factsName: String? { Self.clean(factsFile) }

    public var leadName: String? { Self.clean(leadFolder) }

    static func clean(_ value: String) -> String? {
        let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name.contains(FolderSchemeEngine.separator) ? nil : name
    }
}

public struct SchemeFolder: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var children: [SchemeFolder]

    public init(id: String = UUID().uuidString, name: String, children: [SchemeFolder] = []) {
        self.id = id
        self.name = name
        self.children = children
    }
}
