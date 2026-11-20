import Foundation

public struct ReadDriveFileTool: ToolPort {
    private let drive: any DrivePort
    private let root: @Sendable () -> String?

    public init(drive: any DrivePort, root: @escaping @Sendable () -> String?) {
        self.drive = drive
        self.root = root
    }

    public static let toolName = "read_drive_file"

    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .drive }
    public var kit: ToolKit { .files }
    public var manifestID: String { "DRIVE_FILE_READ" }
    public var parameters: [ToolParameter] { [ToolParameter("file", required: true), ToolParameter("project")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let fileName = input.text("file")
        guard fileName.isEmpty == false else { return .failure("assistant.file.whichFile") }
        guard var folderID = DriveFolders.base(scope, root: root) else { return .failure("assistant.drive.noFolder") }
        let query = input.optionalText("project") ?? scope.projectID ?? ""
        do {
            if query.isEmpty == false {
                guard let folder = try await DriveFolders.child(query, in: folderID, drive: drive) else {
                    return .failure("assistant.offers.projectMissing", query)
                }
                folderID = folder.id
            }
            guard let file = try await drive.findFile(named: fileName, in: folderID) else {
                return .failure("assistant.file.notFound", fileName)
            }
            guard let text = try await drive.text(of: file) else {
                return ToolResult(.make("assistant.file.noText", file.name))
            }
            return ToolResult(lines: [.make("assistant.file.content", file.name), .raw(""), .raw(text)])
        } catch PortFailure.notConnected {
            return .notConnected("google")
        } catch {
            return .failure("assistant.file.readFailed", PortFailure.detail(of: error))
        }
    }
}
