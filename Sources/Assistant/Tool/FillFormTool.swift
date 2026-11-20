import Core
import Foundation
import PDFKit

public struct FillFormTool: ToolPort {
    static let defaultRole = "questionnaire"

    private let files: ConversationFileStore
    private let projects: any ProjectListPort
    private let folders: any ProjectFolderPort
    private let text: any TextPort

    public init(files: ConversationFileStore, projects: any ProjectListPort, folders: any ProjectFolderPort, text: any TextPort) {
        self.files = files
        self.projects = projects
        self.folders = folders
        self.text = text
    }

    public static let toolName = "fill_form"

    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var runningKey: String { "assistant.running.fill_form" }
    public var parameters: [ToolParameter] {
        [ToolParameter("file", required: true), ToolParameter("values"), ToolParameter("project"), ToolParameter("role"),
         ToolParameter("name")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let path = input.text("file")
        let picked: ConversationFileStore.Picked
        switch await files.pick(path, in: scope.conversation, earth: scope.earth) {
        case .picked(let found): picked = found
        case .failed(let failure): return EarthFileText.failure(failure)
        }
        guard let document = PDFDocument(data: picked.data) else { return .failure("assistant.form.notPDF", picked.name) }
        let fields = Self.fields(in: document)
        guard fields.isEmpty == false else { return .failure("assistant.form.noFields", picked.name) }
        let values = Self.values(in: input.values["values"] ?? "")
        guard values.isEmpty == false else {
            let rows = fields.map { "\u{2022} \($0.fieldName ?? "") (\(Self.kind($0)))\(Self.current($0).map { ": \($0)" } ?? "")" }
            return ToolResult(lines: [.make("assistant.form.fields", picked.name, String(fields.count)), .raw(rows.joined(separator: "\n"))])
        }
        var unknown: [String] = []
        for (key, value) in values {
            let matching = fields.filter { ($0.fieldName ?? "").caseInsensitiveCompare(key) == .orderedSame }
            guard matching.isEmpty == false else {
                unknown.append(key)
                continue
            }
            for field in matching { Self.fill(field, with: value) }
        }
        let empty = Array(Set(fields.filter { Self.current($0) == nil }.compactMap(\.fieldName))).sorted()
        guard let data = document.dataRepresentation() else { return .failure("assistant.form.notPDF", picked.name) }
        let stem = (picked.name as NSString).deletingPathExtension
        let output = FileName.safe(input.optionalText("name") ?? text.text("assistant.form.filledName", [stem]), replacement: "-", fallback: stem)
        let fileName = output.lowercased().hasSuffix(".pdf") ? output : output + ".pdf"
        let target: (project: String?, role: String?, earth: String?, label: String)
        if let query = input.optionalText("project") {
            let pick = ProjectPickEngine.pick(query, focused: scope.projectID, in: await projects.projects())
            guard case .one(let entry) = pick else { return ProjectPickEngine.failure(pick, query: query) ?? .failure("assistant.projects.none") }
            let role = input.optionalText("role")?.lowercased() ?? Self.defaultRole
            let roles = await folders.roles()
            guard roles.contains(role) else { return .failure("assistant.folder.badRole", role, roles.joined(separator: ", ")) }
            target = (entry.id, role, nil, "\(entry.title) \u{00B7} \(role)")
        } else {
            guard scope.earth else { return EarthFileText.failure(.closed(fileName)) }
            let folder = (path as NSString).deletingLastPathComponent
            let earth = path.contains("/") ? (folder as NSString).appendingPathComponent(fileName) : fileName
            target = (nil, nil, earth, earth)
        }
        let ref: AttachmentRef
        do {
            ref = try files.keep(Attachment(filename: fileName, mimeType: "application/pdf", data: data))
        } catch {
            Log.failure("FormUnsaved", detail: String(describing: error))
            return EarthFileText.failure(.failed(fileName))
        }
        let filled = values.count - unknown.count
        let detail = text.count("assistant.form.detail", filled, [String(empty.count), target.label])
        let card = Proposal(action: .formFill(FormFill(file: ref, project: target.project, role: target.role, earthPath: target.earth)),
                            title: fileName, detail: detail)
        var lines: [Phrase] = [.make("assistant.form.waiting", fileName, String(filled), target.label)]
        if unknown.isEmpty == false { lines.append(.make("assistant.form.unknown", unknown.joined(separator: ", "))) }
        if empty.isEmpty == false { lines.append(.make("assistant.form.empty", empty.joined(separator: ", "))) }
        return ToolResult(lines: lines, cards: [.proposal(card)])
    }

    static func fields(in document: PDFDocument) -> [PDFAnnotation] {
        (0..<document.pageCount).compactMap { document.page(at: $0) }.flatMap(\.annotations).filter {
            $0.type == PDFAnnotationSubtype.widget.rawValue && $0.widgetFieldType != .signature && ($0.fieldName ?? "").isEmpty == false
                && $0.isReadOnly == false
        }
    }

    static func values(in text: String) -> [(String, String)] {
        text.components(separatedBy: CharacterSet(charactersIn: ";\n")).compactMap { part in
            let pair = part.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pair.count == 2, pair[0].isEmpty == false else { return nil }
            return (pair[0], pair[1])
        }
    }

    static func checkbox(_ field: PDFAnnotation) -> Bool {
        field.widgetFieldType == .button && field.widgetControlType == .checkBoxControl
    }

    static func kind(_ field: PDFAnnotation) -> String {
        if checkbox(field) { return "checkbox" }
        return field.widgetFieldType == .choice ? "choice" : "text"
    }

    static func current(_ field: PDFAnnotation) -> String? {
        if checkbox(field) { return field.buttonWidgetState == .onState ? "true" : nil }
        let value = (field.widgetStringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    static func fill(_ field: PDFAnnotation, with value: String) {
        if checkbox(field) {
            let on = ["true", "ja", "yes", "x", "1"].contains(value.lowercased())
            field.buttonWidgetState = on ? .onState : .offState
        } else {
            field.widgetStringValue = value
        }
    }
}
