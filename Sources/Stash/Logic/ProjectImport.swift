import Foundation
import SwiftData

public struct ProjectImportResult: Equatable {
    public var projectsAdded = 0
    public var linesAdded = 0
    public var linesMerged = 0
    public var skipped = 0
}

@MainActor
public enum ProjectImport {
    public static let header = ["Projekt", "Nummer", "Pos", "Menge", "Baugruppe"]

    public static func isProjectFile(_ rows: [[String: String]]) -> Bool {
        guard let first = rows.first else { return false }
        return first["Projekt"] != nil && first["Pos"] != nil && first["Menge"] != nil
    }

    public static func apply(_ rows: [[String: String]], into context: ModelContext) throws -> ProjectImportResult {
        var result = ProjectImportResult()
        var projects = try context.fetch(FetchDescriptor<Project>())
        var lines = try context.fetch(FetchDescriptor<ProjectLine>())
        let positions = Set(try context.fetch(FetchDescriptor<Item>()).map(\.position))
        for row in rows {
            let name = (row["Projekt"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let number = (row["Nummer"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, let position = Int((row["Pos"] ?? "").trimmingCharacters(in: .whitespaces)), positions.contains(position),
                  let qty = Int((row["Menge"] ?? "").trimmingCharacters(in: .whitespaces)), qty > 0 else {
                result.skipped += 1
                continue
            }
            let assembly = Int((row["Baugruppe"] ?? "").trimmingCharacters(in: .whitespaces)) ?? 0
            let project: Project
            if let found = projects.first(where: { $0.name == name && $0.number == number }) {
                project = found
            } else {
                project = Project(name: name, number: number)
                context.insert(project)
                projects.append(project)
                result.projectsAdded += 1
            }
            let merged = lines.contains { $0.projectUID == project.uid && $0.position == position && $0.assemblyPosition == assembly && $0.state == .need }
            let line = try ProjectEngine.addItem(to: project, position: position, qty: qty, assembly: assembly, lines: lines, context: context)
            if merged { result.linesMerged += 1 } else { result.linesAdded += 1; lines.append(line) }
        }
        try context.save()
        return result
    }

    public static func rows(projects: [Project], lines: [ProjectLine]) -> [[String]] {
        var result: [[String]] = []
        for project in projects.sorted(by: { ($0.created, $0.name) < ($1.created, $1.name) }) {
            for line in ProjectEngine.lines(of: project, in: lines) {
                result.append([project.name, project.number, String(line.position), String(line.qty),
                               line.assemblyPosition == 0 ? "" : String(line.assemblyPosition)])
            }
        }
        return result
    }
}

public enum ProjectProposalEngine {
    public struct Part: Equatable {
        public let position: Int
        public let qty: Int
    }

    public static func parse(_ text: String) -> (parts: [Part], rejected: [String]) {
        var parts: [Part] = []
        var rejected: [String] = []
        let separators = CharacterSet(charactersIn: ",;\n")
        for token in text.components(separatedBy: separators) {
            let trimmed = token.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let pieces = trimmed.split(whereSeparator: { ":xX×".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pieces.count == 2, let position = Int(pieces[0].replacingOccurrences(of: "IN-", with: "").replacingOccurrences(of: "#", with: "")),
                  let qty = Int(pieces[1]), qty > 0, position > 0 else {
                rejected.append(trimmed)
                continue
            }
            if let index = parts.firstIndex(where: { $0.position == position }) {
                parts[index] = Part(position: position, qty: parts[index].qty + qty)
            } else {
                parts.append(Part(position: position, qty: qty))
            }
        }
        return (parts, rejected)
    }
}

public enum ProjectImportDetect {
    public static func matches(_ rows: [[String: String]]) -> Bool {
        guard let first = rows.first else { return false }
        return first["Projekt"] != nil && first["Pos"] != nil && first["Menge"] != nil && first["Artikelbezeichnung"] == nil
    }
}
