import Foundation

public struct FileDraft: Codable, Sendable, Equatable {
    enum Format: String, Codable, Sendable, CaseIterable {
        case text, csv, pdf

        var fileExtension: String { self == .text ? "txt" : rawValue }

        var mimeType: String {
            switch self {
            case .text: "text/plain"
            case .csv: "text/csv"
            case .pdf: "application/pdf"
            }
        }
    }

    var fileName: String
    var format: Format
    var title: String
    var content: String
    var projectNumber: String?
    var savedPath: String?

    init(fileName: String, format: Format, title: String, content: String, projectNumber: String? = nil,
         savedPath: String? = nil) {
        self.fileName = fileName
        self.format = format
        self.title = title
        self.content = content
        self.projectNumber = projectNumber
        self.savedPath = savedPath
    }

    var rows: [[String]] {
        content.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line in
                line.split(separator: ";", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
            }
            .filter { $0.contains(where: { $0.isEmpty == false }) }
    }

    var fullName: String {
        fileName.lowercased().hasSuffix(".\(format.fileExtension)") ? fileName : "\(fileName).\(format.fileExtension)"
    }
}
