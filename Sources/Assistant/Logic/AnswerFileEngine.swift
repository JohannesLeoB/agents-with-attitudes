import Foundation

enum AnswerFileEngine {
    static func files(name: String, input: ToolInput, cards: [ContentBlock], isError: Bool) -> [AnswerFile] {
        guard !isError else { return [] }
        var found: [AnswerFile] = []
        switch name {
        case ReadFileTool.toolName:
            let path = input.text("path")
            let first = max(1, input.integer("offset") ?? 1)
            let lines = input.integer("limit").map { first...(first + max(1, $0) - 1) } ?? (input.integer("offset") == nil ? nil : first...Int.max)
            found.append(AnswerFile(name: (path as NSString).lastPathComponent, place: .earth(path), lines: lines, consulted: true))
        case WriteFileTool.toolName, EditFileTool.toolName:
            let path = input.text("path")
            found.append(AnswerFile(name: (path as NSString).lastPathComponent, place: .earth(path)))
        default:
            break
        }
        for card in cards {
            switch card {
            case .proposal(let proposal):
                guard case .formFill(let fill) = proposal.action else { continue }
                found.append(AnswerFile(name: fill.file.fileName, place: .attachment(fill.file)))
            case .fileDraft(let draft):
                guard let path = draft.savedPath else { continue }
                found.append(AnswerFile(name: (path as NSString).lastPathComponent, place: .saved(path)))
            default:
                continue
            }
        }
        return found
    }

    static func merged(_ files: [AnswerFile], _ more: [AnswerFile]) -> [AnswerFile] {
        var result = files
        for file in more {
            if let index = result.firstIndex(where: { $0.id == file.id }) {
                result[index] = file.lines == nil && file.consulted ? result[index] : file
            } else {
                result.append(file)
            }
        }
        return result
    }
}
