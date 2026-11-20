import Core
import Foundation

public struct CitedSource: Equatable, Sendable, Identifiable {
    public enum Place: Equatable, Sendable {
        case web(String)
        case file(AnswerFile)
    }

    public let number: Int
    public let title: String
    public let short: String
    public let detail: String
    public let place: Place

    public var id: Int { number }
}

public enum CitationEngine {
    static func cited(_ blocks: [ContentBlock], sources: [WebSource]) -> String? {
        var text = ""
        var paragraph = false
        var marked = false
        for block in blocks {
            guard let object = ContentEngine.object(block), object["type"] as? String == "text" else {
                paragraph = text.isEmpty == false
                continue
            }
            if paragraph { text += "\n\n" }
            paragraph = false
            let piece = object["text"] as? String ?? ""
            let numbers = numbers(object["citations"], in: sources)
            guard numbers.isEmpty == false else {
                text += piece
                continue
            }
            marked = true
            let body = piece.replacing(/\s+$/, with: "")
            text += body + numbers.map(ProseEngine.citation).joined() + piece.dropFirst(body.count)
        }
        guard marked else { return nil }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func numbers(_ citations: Any?, in sources: [WebSource]) -> [Int] {
        var numbers: [Int] = []
        for citation in citations as? [[String: Any]] ?? [] {
            guard let url = citation["url"] as? String, let index = sources.firstIndex(where: { $0.url == url }),
                  numbers.contains(index + 1) == false else { continue }
            numbers.append(index + 1)
        }
        return numbers
    }

    public static func sources(_ blocks: [TurnBlock]) -> [CitedSource] {
        var found: [CitedSource] = []
        for block in blocks {
            guard case .sources(let sources) = block else { continue }
            for source in sources where found.contains(where: { $0.place == .web(source.url) }) == false {
                found.append(CitedSource(number: found.count + 1, title: source.title.isEmpty ? source.host : source.title, short: source.host,
                                         detail: source.url, place: .web(source.url)))
            }
        }
        for block in blocks {
            guard case .answerFile(let file) = block, file.consulted else { continue }
            let detail = switch file.place {
            case .earth(let path): path
            case .attachment(let ref): ref.fileName
            case .saved(let path): path
            }
            found.append(CitedSource(number: found.count + 1, title: file.name, short: file.name, detail: detail, place: .file(file)))
        }
        return found
    }

    public static func located(_ blocks: [TurnBlock]) -> AnswerFile? {
        blocks.reversed().lazy.compactMap { block -> AnswerFile? in
            guard case .answerFile(let file) = block, file.consulted, file.lines != nil else { return nil }
            return file
        }.first
    }

    public static func outputs(_ blocks: [TurnBlock]) -> [AnswerFile] {
        blocks.compactMap { block in
            guard case .answerFile(let file) = block, file.consulted == false else { return nil }
            return file
        }
    }
}
