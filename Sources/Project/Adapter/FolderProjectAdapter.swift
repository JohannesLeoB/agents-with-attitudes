import Foundation

public struct FolderProjectAdapter: FolderBundlePort {
    public static let kind = "folder"

    static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey, .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey,
    ]

    let root: URL
    let scheme: FolderScheme

    public init(root: URL, scheme: FolderScheme) {
        self.root = root
        self.scheme = scheme
    }

    public var kind: String { Self.kind }

    public var inlet: String { Self.kind }

    public func projects() async throws -> [Project] {
        let found = try Self.entries(of: root, path: "").filter(\.folder).map(project)
        let repeated = Set(Dictionary(grouping: found, by: \.id).filter { $0.value.count > 1 }.keys)
        return found.map { repeated.contains($0.id) ? $0.identified(by: $0.name) : $0 }
    }

    public func contribution(to project: Project) async throws -> ProjectContribution {
        let folder = try await self.folder(of: project)
        let manager = FileManager.default
        let missing = FolderSchemeEngine.paths(scheme.folders).filter { path in
            var directory: ObjCBool = false
            return !manager.fileExists(atPath: folder.appendingPathComponent(path, isDirectory: true).path, isDirectory: &directory)
                || !directory.boolValue
        }
        var roles: [ProjectRole: String] = [:]
        for role in ProjectRole.allCases {
            if let path = scheme.path(for: role) { roles[role] = path }
        }
        let root = Self.node(folder, path: "")
        return .folder(FolderContribution(inlet: inlet, root: root, missing: missing, roles: roles))
    }

    public func children(of node: ProjectNode) async throws -> [ProjectNode] {
        try Self.entries(of: node.url, path: node.path)
    }

    public func recent(in project: Project, limit: Int) async throws -> [ProjectNode] {
        let folder = try await self.folder(of: project)
        let walk = Task.detached(priority: .utility) { Self.newest(below: folder, limit: limit) }
        return await withTaskCancellationHandler { await walk.value } onCancel: { walk.cancel() }
    }

    public func proposal(for draft: ProjectDraft, among projects: [Project]) throws -> ProjectProposal {
        guard RootNameParser.numbered(scheme.rootPattern) else { throw ProjectFailure.noPattern }
        let serial = ProjectListEngine.nextSerial(year: draft.year, among: projects)
        return ProjectProposal(
            id: RootNameParser.id(year: draft.year, serial: serial),
            name: RootNameParser.name(scheme.rootPattern, year: draft.year, serial: serial, customer: draft.customer, code: draft.code))
    }

    public func create(_ draft: ProjectDraft, among projects: [Project]) async throws -> Project {
        let known = try await self.projects() + projects
        let proposal = try proposal(for: draft, among: known)
        let folder = root.appendingPathComponent(proposal.name, isDirectory: true)
        let manager = FileManager.default
        guard !manager.fileExists(atPath: folder.path) else { throw ProjectFailure.exists }
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: false)
            for path in FolderSchemeEngine.paths(scheme.folders) {
                try manager.createDirectory(at: folder.appendingPathComponent(path, isDirectory: true), withIntermediateDirectories: true)
            }
        } catch {
            throw ProjectFailure.unwritable
        }
        return project(Self.node(folder, path: ""))
    }

    public func add(folder path: String, in project: Project) async throws {
        let folder = try await self.folder(of: project)
        do {
            try FileManager.default.createDirectory(at: folder.appendingPathComponent(path, isDirectory: true), withIntermediateDirectories: true)
        } catch {
            throw ProjectFailure.unwritable
        }
    }

    public func place(_ file: URL, as role: ProjectRole, in project: Project) async throws -> URL {
        guard let path = scheme.path(for: role) else { throw ProjectFailure.noRoleFolder }
        let target = try await folder(of: project).appendingPathComponent(path, isDirectory: true)
        let manager = FileManager.default
        do {
            try manager.createDirectory(at: target, withIntermediateDirectories: true)
            let destination = Self.free(file.lastPathComponent, in: target)
            try manager.copyItem(at: file, to: destination)
            return destination
        } catch {
            throw ProjectFailure.unwritable
        }
    }

    func project(_ node: ProjectNode) -> Project {
        let parsed = RootNameParser.read(node.name, pattern: scheme.rootPattern)
        let id = parsed.flatMap { name in name.year.flatMap { year in name.serial.map { RootNameParser.id(year: year, serial: $0) } } }
        return Project(id: id ?? node.name, year: id == nil ? nil : parsed?.year, serial: id == nil ? nil : parsed?.serial,
                       customer: parsed?.customer ?? "", code: parsed?.code ?? "", name: node.name, modified: node.modified,
                       connectors: [inlet])
    }

    func folder(of project: Project) async throws -> URL {
        let direct = root.appendingPathComponent(project.name, isDirectory: true)
        var directory: ObjCBool = false
        if FileManager.default.fileExists(atPath: direct.path, isDirectory: &directory), directory.boolValue {
            return direct
        }
        guard let found = try await projects().first(where: { $0.id == project.id }) else { throw ProjectFailure.unknownProject }
        return root.appendingPathComponent(found.name, isDirectory: true)
    }

    static func entries(of folder: URL, path: String) throws -> [ProjectNode] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants])
        return urls.map { url in
            node(url, path: path.isEmpty ? url.lastPathComponent : path + FolderSchemeEngine.separator + url.lastPathComponent)
        }
        .sorted { left, right in
            if left.folder != right.folder { return left.folder }
            return left.name.localizedStandardCompare(right.name) == .orderedAscending
        }
    }

    static func node(_ url: URL, path: String) -> ProjectNode {
        let values = try? url.resourceValues(forKeys: Set(keys))
        let folder = values?.isDirectory == true && values?.isPackage != true
        let cloud = !folder && values?.isUbiquitousItem == true && values?.ubiquitousItemDownloadingStatus == .notDownloaded
        return ProjectNode(url: url, path: path, folder: folder, size: folder ? nil : values?.fileSize,
                           modified: values?.contentModificationDate, cloud: cloud)
    }

    static func newest(below folder: URL, limit: Int) -> [ProjectNode] {
        guard let walk = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var found: [ProjectNode] = []
        let base = folder.standardizedFileURL.path
        while !Task.isCancelled, let url = walk.nextObject() as? URL {
            let path = String(url.standardizedFileURL.path.dropFirst(base.count + 1))
            let node = node(url, path: path)
            guard !node.folder, node.modified != nil else { continue }
            found.append(node)
            if found.count > limit {
                found.sort { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
                found.removeLast()
            }
        }
        return found.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    public static func folders(below folder: URL) -> [SchemeFolder] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants])) ?? []
        return urls.map { node($0, path: $0.lastPathComponent) }
            .filter(\.folder)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .map { SchemeFolder(name: $0.name, children: folders(below: $0.url)) }
    }

    static func free(_ name: String, in folder: URL) -> URL {
        let manager = FileManager.default
        let candidate = folder.appendingPathComponent(name)
        guard manager.fileExists(atPath: candidate.path) else { return candidate }
        let stem = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var index = 2
        while true {
            let next = stem + " " + String(index) + (ext.isEmpty ? "" : "." + ext)
            let url = folder.appendingPathComponent(next)
            if !manager.fileExists(atPath: url.path) { return url }
            index += 1
        }
    }
}
