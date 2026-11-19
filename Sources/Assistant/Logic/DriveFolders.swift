import Foundation

enum DriveFolders {
    static func base(_ scope: ToolScope, root: @Sendable () -> String?) -> String? {
        scope.driveFolderID ?? root().flatMap { $0.isEmpty ? nil : $0 }
    }

    static func child(_ query: String, in folderID: String, drive: any DrivePort) async throws -> DriveEntry? {
        let needle = query.lowercased()
        return try await drive.list(folderID: folderID).first { $0.isFolder && $0.name.lowercased().contains(needle) }
    }
}
