import Foundation

public struct AnswerFile: Codable, Sendable, Equatable, Hashable, Identifiable {
    public enum Place: Codable, Sendable, Equatable, Hashable {
        case earth(String)
        case attachment(AttachmentRef)
    }

    public let name: String
    public let place: Place
    public let lines: ClosedRange<Int>?

    init(name: String, place: Place, lines: ClosedRange<Int>? = nil) {
        self.name = name
        self.place = place
        self.lines = lines
    }

    public var id: String {
        switch place {
        case .earth(let path): "earth:" + path
        case .attachment(let ref): "attachment:" + ref.relativePath
        }
    }
}

enum AnswerFileEngine {
    static func files(name: String, input: ToolInput, cards: [ContentBlock], isError: Bool) -> [AnswerFile] {
        guard !isError else { return [] }
        var found: [AnswerFile] = []
        switch name {
        case "read_file":
            let path = input.text("path")
            let first = max(1, input.integer("offset") ?? 1)
            let lines = input.integer("limit").map { first...(first + max(1, $0) - 1) } ?? (input.integer("offset") == nil ? nil : first...Int.max)
            found.append(AnswerFile(name: (path as NSString).lastPathComponent, place: .earth(path), lines: lines))
        case "write_file", "edit_file":
            let path = input.text("path")
            found.append(AnswerFile(name: (path as NSString).lastPathComponent, place: .earth(path)))
        default:
            break
        }
        for card in cards {
            guard case .proposal(let proposal) = card, case .formFill(let fill) = proposal.action else { continue }
            found.append(AnswerFile(name: fill.file.fileName, place: .attachment(fill.file)))
        }
        return found
    }

    static func merged(_ files: [AnswerFile], _ more: [AnswerFile]) -> [AnswerFile] {
        var result = files
        for file in more {
            if let index = result.firstIndex(where: { $0.id == file.id }) {
                result[index] = file.lines == nil ? result[index] : file
            } else {
                result.append(file)
            }
        }
        return result
    }
}
