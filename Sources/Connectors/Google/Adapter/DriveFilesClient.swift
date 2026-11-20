import Assistant
import Core
import Foundation
import Hub
import Mail

struct DriveFilesClient: FilesPort {
    let drive: any DriveFetchPort
    let projectsRoot: String

    func projectFolders() async throws -> [FileFolder] {
        try await drive.listFolder(folderID: projectsRoot).filter(\.isFolder).map { FileFolder(id: $0.id, name: $0.name) }
    }

    func drives() async throws -> [FileFolder] {
        [FileFolder(id: FileFolder.ownDrive, name: "")] + (try await drive.listDrives()).map { FileFolder(id: $0.id, name: $0.name) }
    }

    func files(in folderID: String) async throws -> [FileEntry] {
        try await drive.listFolder(folderID: folderID)
            .filter { $0.isFolder || !$0.isNative }
            .map { FileEntry(id: $0.id, name: $0.name, mimeType: $0.mimeType, isFolder: $0.isFolder, size: $0.size) }
    }

    func read(_ fileID: String) async throws -> Data {
        try await drive.downloadContent(fileID: fileID)
    }

    func put(name: String, mimeType: String, data: Data, into folderID: String) async throws -> FileEntry {
        let file = try await drive.uploadFile(name: name, mimeType: mimeType, data: data, parentFolderID: folderID)
        return FileEntry(id: file.id, name: file.name, mimeType: file.mimeType)
    }
}
