import Core
import Foundation

public struct SkillStore: Sendable {
    public static let folderName = "Skills"
    static let fileExtension = "md"
    static let fence = "---"

    private let folder: @Sendable () -> URL

    public init(earth: @escaping @Sendable () -> URL = { EarthFolderStore.folder() }) {
        folder = {
            earth().appendingPathComponent(EarthFolderStore.assistant, isDirectory: true)
                .appendingPathComponent(SkillStore.folderName, isDirectory: true)
        }
    }

    public func prepare() {
        try? FileManager.default.createDirectory(at: folder(), withIntermediateDirectories: true)
    }

    func all() -> [Skill] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder(), includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.pathExtension.lowercased() == Self.fileExtension }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url in
                guard let data = FileManager.default.contents(atPath: url.path), let text = String(data: data, encoding: .utf8) else {
                    return nil
                }
                return Self.parse(text, fallback: url.deletingPathExtension().lastPathComponent)
            }
    }

    func skill(named name: String) -> Skill? {
        let needle = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all().first { $0.name.lowercased() == needle }
    }

    static func parse(_ text: String, fallback: String) -> Skill {
        var lines = text.components(separatedBy: "\n")
        var head: [String: String] = [:]
        if lines.first?.trimmingCharacters(in: .whitespaces) == fence,
           let end = lines.dropFirst().firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == fence }) {
            for line in lines[1..<end] {
                let pair = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard pair.count == 2 else { continue }
                head[pair[0].lowercased()] = pair[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            }
            lines = Array(lines[(end + 1)...])
        }
        let name = head["name"].flatMap { $0.isEmpty ? nil : $0 } ?? fallback
        let body = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return Skill(name: name, description: head["description"] ?? "", text: body)
    }
}
