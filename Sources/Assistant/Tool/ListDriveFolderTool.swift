import Foundation

public struct ListDriveFolderTool: ToolPort {
    static let rowLimit = 30

    private let drive: any DrivePort
    private let root: @Sendable () -> String?

    public init(drive: any DrivePort, root: @escaping @Sendable () -> String?) {
        self.drive = drive
        self.root = root
    }

    public static let toolName = "list_drive_folder"

    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .drive }
    public var kit: ToolKit { .files }
    public var manifestID: String { "DRIVE_ASSISTANT_LIST" }
    public var parameters: [ToolParameter] { [ToolParameter("subfolder")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let folderID = DriveFolders.base(scope, root: root) else { return .failure("assistant.drive.noFolder") }
        let filter = input.text("subfolder").lowercased()
        do {
            var files = try await drive.list(folderID: folderID)
            var subfolder: String?
            if filter.isEmpty == false {
                guard let sub = files.first(where: { $0.isFolder && $0.name.lowercased().contains(filter) }) else {
                    let folders = files.filter(\.isFolder).map(\.name).joined(separator: ", ")
                    return ToolResult(.make("assistant.drive.subfolderMissing", filter, folders))
                }
                files = try await drive.list(folderID: sub.id)
                subfolder = sub.name
            }
            return format(files, subfolder: subfolder)
        } catch PortFailure.notConnected {
            return .notConnected("google")
        } catch {
            return .failure("assistant.drive.failed", PortFailure.detail(of: error))
        }
    }

    private func format(_ files: [DriveEntry], subfolder: String?) -> ToolResult {
        guard files.isEmpty == false else {
            return ToolResult(subfolder.map { .make("assistant.drive.emptySub", $0) } ?? .make("assistant.drive.emptyRoot"))
        }
        let header: Phrase = subfolder.map { .make("assistant.drive.headerSub", $0, String(files.count)) }
            ?? .make("assistant.drive.headerRoot", String(files.count))
        var lines = [header]
        for file in files.prefix(Self.rowLimit) {
            let day = file.modifiedAt.map { " \u{2014} " + ListingEngine.shortDay($0) } ?? ""
            lines.append(.raw("\u{2022} \(file.name) [\(file.kind)]\(day)"))
        }
        if files.count > Self.rowLimit { lines.append(.make("assistant.drive.more", String(files.count - Self.rowLimit))) }
        return ToolResult(lines: lines)
    }
}
