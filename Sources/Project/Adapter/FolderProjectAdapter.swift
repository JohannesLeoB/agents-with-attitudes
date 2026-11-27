import Core
import Foundation

public struct FolderProjectAdapter: FolderBundlePort {
    static let downloadPause: Duration = .seconds(2)

    static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey, .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey,
    ]

    let root: URL
    let scheme: FolderScheme

    public init(root: URL, scheme: FolderScheme) {
        self.root = root
        self.scheme = scheme
    }

    public let connector = "folder"

    public func projects() async throws -> [Project] {
        try located().map(\.project)
    }

    public func contribution(to project: Project) async throws -> ProjectContribution {
        let folder = try await self.folder(of: project)
        let manager = FileManager.default
        let missing = project.lead ? [] : FolderSchemeEngine.paths(scheme.folders).filter { path in
            var directory: ObjCBool = false
            return !manager.fileExists(atPath: folder.appendingPathComponent(path, isDirectory: true).path, isDirectory: &directory)
                || !directory.boolValue
        }
        var roles: [ProjectRole: String] = [:]
        for role in ProjectRole.allCases {
            if let path = scheme.path(for: role) { roles[role] = path }
        }
        let root = Self.node(folder, path: "")
        return .folder(FolderContribution(connector: connector, root: root, missing: missing, roles: roles))
    }

    public func write(_ facts: ProjectFacts, to project: Project) async throws {
        guard let file = scheme.factsName else { throw ProjectFailure.noFactsFile }
        guard project.factsLoaded else { throw ProjectFailure.factsUnreadable }
        let folder = try await self.folder(of: project)
        try Self.store(facts, over: project.facts, in: folder, file: file)
    }

    public func children(of node: ProjectNode) async throws -> [ProjectNode] {
        try Self.entries(of: node.url, path: node.path).filter { !(node.path.isEmpty && $0.name == scheme.factsName) }
    }

    public func recent(in project: Project, limit: Int) async throws -> [ProjectNode] {
        let folder = try await self.folder(of: project)
        let skip = scheme.factsName
        let walk = Task.detached(priority: .utility) { Self.newest(below: folder, limit: limit, skipping: skip) }
        return await withTaskCancellationHandler { await walk.value } onCancel: { walk.cancel() }
    }

    public func proposal(for draft: ProjectDraft, among projects: [Project]) throws -> ProjectProposal {
        if draft.start == .lead {
            guard let leads = scheme.leadName else { throw ProjectFailure.noLeadFolder }
            return ProjectProposal(id: nil, name: leads + FolderSchemeEngine.separator + Self.leadName(draft), folders: [])
        }
        guard RootNameParser.numbered(scheme.rootPattern) else { throw ProjectFailure.noPattern }
        let serial = ProjectListEngine.nextSerial(year: draft.year, among: projects)
        return ProjectProposal(
            id: RootNameParser.id(year: draft.year, serial: serial),
            name: RootNameParser.name(scheme.rootPattern, year: draft.year, serial: serial, customer: draft.customer, code: draft.code),
            folders: FolderSchemeEngine.lines(scheme.folders).filter { $0.level == 0 }.map(\.path))
    }

    public func create(_ draft: ProjectDraft, among projects: [Project]) async throws -> Project {
        let known = try await self.projects() + projects
        let proposal = try proposal(for: draft, among: known)
        let folder = root.appendingPathComponent(proposal.name, isDirectory: true)
        let manager = FileManager.default
        guard !manager.fileExists(atPath: folder.path) else { throw ProjectFailure.exists }
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: draft.start == .lead)
            if draft.start != .lead {
                for path in FolderSchemeEngine.paths(scheme.folders) {
                    try manager.createDirectory(at: folder.appendingPathComponent(path, isDirectory: true), withIntermediateDirectories: true)
                }
            }
            if let file = scheme.factsName { try Self.store(draft.facts, over: .empty, in: folder, file: file) }
        } catch {
            throw error as? ProjectFailure ?? .unwritable
        }
        return project(Self.node(folder, path: ""), lead: draft.start == .lead)
    }

    public func promote(_ lead: Project, year: Int, among projects: [Project]) async throws -> Project {
        guard lead.factsLoaded else { throw ProjectFailure.factsUnreadable }
        let source = try await folder(of: lead)
        let known = try await self.projects() + projects
        let draft = ProjectDraft(customer: lead.customer, title: lead.facts.title, code: lead.code, year: year)
        let proposal = try proposal(for: draft, among: known)
        let target = root.appendingPathComponent(proposal.name, isDirectory: true)
        let manager = FileManager.default
        guard !manager.fileExists(atPath: target.path) else { throw ProjectFailure.exists }
        var facts = lead.facts
        facts.lead = false
        do {
            if let file = scheme.factsName { try Self.store(facts, over: lead.facts, in: source, file: file) }
            try manager.moveItem(at: source, to: target)
            for path in FolderSchemeEngine.paths(scheme.folders) {
                try manager.createDirectory(at: target.appendingPathComponent(path, isDirectory: true), withIntermediateDirectories: true)
            }
        } catch {
            throw error as? ProjectFailure ?? .unwritable
        }
        return project(Self.node(target, path: ""), lead: false)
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
        let target = try await roleFolder(role, in: project)
        do {
            let destination = Self.free(file.lastPathComponent, in: target)
            try FileManager.default.copyItem(at: file, to: destination)
            return destination
        } catch {
            throw ProjectFailure.unwritable
        }
    }

    public func place(_ data: Data, named name: String, as role: ProjectRole, in project: Project) async throws -> URL {
        let target = try await roleFolder(role, in: project)
        do {
            let destination = Self.free(FolderSchemeEngine.safeName(name), in: target)
            try data.write(to: destination, options: .withoutOverwriting)
            return destination
        } catch {
            throw ProjectFailure.unwritable
        }
    }

    private func roleFolder(_ role: ProjectRole, in project: Project) async throws -> URL {
        guard let path = scheme.path(for: role) else { throw ProjectFailure.noRoleFolder }
        let target = try await folder(of: project).appendingPathComponent(path, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        } catch {
            throw ProjectFailure.unwritable
        }
        return target
    }

    public func entries(at path: String, in project: Project) async throws -> [ProjectNode] {
        let url = try await folder(of: project).appendingPathComponent(path, isDirectory: true)
        guard Self.isFolder(url) else { return [] }
        return try Self.entries(of: url, path: path)
    }

    public func read(_ path: String, in project: Project) async throws -> Data? {
        let url = try await folder(of: project).appendingPathComponent(path)
        let read = Self.content(of: url)
        guard read.status != .unreadable else { throw ProjectFailure.unreadable }
        return read.data
    }

    public func download(_ path: String, in project: Project) async {
        guard let folder = try? await folder(of: project) else { return }
        let url = folder.appendingPathComponent(path)
        do { try FileManager.default.startDownloadingUbiquitousItem(at: url) } catch { return }
        while !Task.isCancelled, Self.content(of: URL(fileURLWithPath: url.path)).status == .cloud {
            if Self.downloadFailed(url) { return }
            try? await Task.sleep(for: Self.downloadPause)
        }
    }

    public func downloadFacts(of project: Project) async {
        guard let file = scheme.factsName else { return }
        await download(file, in: project)
    }

    public func write(_ data: Data, to path: String, in project: Project) async throws {
        let url = try await folder(of: project).appendingPathComponent(path)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            throw ProjectFailure.unwritable
        }
    }

    private var leadsURL: URL? {
        scheme.leadName.map { root.appendingPathComponent($0, isDirectory: true) }
    }

    func located() throws -> [(project: Project, url: URL)] {
        let leads = scheme.leadName
        var found = try Self.entries(of: root, path: "").filter { $0.folder && $0.name != leads }.map { (project($0, lead: false), $0.url) }
        if let leadsURL, Self.isFolder(leadsURL) {
            found += try Self.entries(of: leadsURL, path: "").filter(\.folder).map { (project($0, lead: true), $0.url) }
        }
        let repeated = Set(Dictionary(grouping: found, by: \.0.id).filter { $0.value.count > 1 }.keys)
        return found.map { item in (repeated.contains(item.0.id) ? item.0.identified(by: item.0.name) : item.0, item.1) }
    }

    func project(_ node: ProjectNode, lead: Bool) -> Project {
        let read = Self.facts(in: node.url, file: scheme.factsName)
        var facts = read.facts
        facts.lead = facts.lead || lead
        let parsed = lead ? nil : RootNameParser.read(node.name, pattern: scheme.rootPattern)
        let id = parsed.flatMap { name in name.year.flatMap { year in name.serial.map { RootNameParser.id(year: year, serial: $0) } } }
        let customer = parsed?.customer ?? ""
        let code = parsed?.code ?? ""
        return Project(id: id ?? (lead ? (scheme.leadName ?? "") + FolderSchemeEngine.separator + node.name : node.name),
                       year: id == nil ? nil : parsed?.year, serial: id == nil ? nil : parsed?.serial,
                       customer: customer.isEmpty ? facts.customer : customer, code: code.isEmpty ? facts.code : code,
                       name: node.name, modified: node.modified, connectors: [connector], facts: facts, factsStatus: read.status)
    }

    public func folder(of project: Project) async throws -> URL {
        let bases = project.lead ? [leadsURL, root] : [root, leadsURL]
        if let direct = bases.compactMap({ $0?.appendingPathComponent(project.name, isDirectory: true) }).first(where: Self.isFolder) {
            return direct
        }
        guard let found = try located().first(where: { $0.project.id == project.id }) else { throw ProjectFailure.unknownProject }
        return found.url
    }

    static func leadName(_ draft: ProjectDraft) -> String {
        [draft.customer, draft.title].map(FolderSchemeEngine.safeName).filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func isFolder(_ url: URL) -> Bool {
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) && directory.boolValue
    }

    static func facts(in folder: URL, file: String?) -> (facts: ProjectFacts, status: FileReadStatus) {
        guard let file else { return (.empty, .loaded) }
        let read = content(of: folder.appendingPathComponent(file))
        guard let data = read.data else { return (.empty, read.status) }
        guard let facts = try? JSONDecoder().decode(ProjectFacts.self, from: data) else { return (.empty, .unreadable) }
        return (facts, .loaded)
    }

    static func downloadFailed(_ url: URL) -> Bool {
        var fresh = URL(fileURLWithPath: url.path)
        fresh.removeAllCachedResourceValues()
        return (try? fresh.resourceValues(forKeys: [.ubiquitousItemDownloadingErrorKey]))?.ubiquitousItemDownloadingError != nil
    }

    static func content(of url: URL) -> (data: Data?, status: FileReadStatus) {
        guard FileManager.default.fileExists(atPath: url.path) else { return (nil, .loaded) }
        let values = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey])
        if values?.isUbiquitousItem == true && values?.ubiquitousItemDownloadingStatus == .notDownloaded { return (nil, .cloud) }
        guard let data = try? Data(contentsOf: url) else { return (nil, .unreadable) }
        return (data, .loaded)
    }

    static func store(_ facts: ProjectFacts, over old: ProjectFacts, in folder: URL, file: String) throws {
        let url = folder.appendingPathComponent(file)
        let read = content(of: url)
        guard read.status == .loaded else { throw ProjectFailure.factsUnreadable }
        var merged: [String: Any] = [:]
        if let data = read.data {
            guard let stored = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw ProjectFailure.factsUnreadable }
            merged = stored
        }
        let before = try object(old)
        var changed = false
        for (key, value) in try object(facts) {
            if let inner = value as? [String: Any], let past = before[key] as? [String: Any] {
                var kept = merged[key] as? [String: Any] ?? [:]
                for (name, entry) in inner where !same(past[name], entry) { kept[name] = entry }
                for name in past.keys where inner[name] == nil { kept[name] = nil }
                guard !same(past, inner) else { continue }
                merged[key] = kept
                changed = true
            } else if let list = value as? [Any], let readable = readable[key] {
                guard !same(before[key], list) else { continue }
                let stored = merged[key] as? [Any] ?? []
                let unknown = UnknownKeys.found(stored: stored.filter(readable), read: before[key] ?? [Any]())
                merged[key] = (unknown?.object(list) as? [Any] ?? list) + stored.filter { !readable($0) }
                changed = true
            } else if !same(before[key], value) {
                merged[key] = value
                changed = true
            }
        }
        guard changed else { return }
        let data = try JSONSerialization.data(withJSONObject: merged, options: [.prettyPrinted, .sortedKeys])
        let date = (try? folder.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            throw ProjectFailure.unwritable
        }
        guard let date else { return }
        var values = URLResourceValues()
        values.contentModificationDate = date
        var target = folder
        try? target.setResourceValues(values)
    }

    static func object(_ facts: ProjectFacts) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(facts)) as? [String: Any] ?? [:]
    }

    static let readable: [String: @Sendable (Any) -> Bool] = [
        "links": { decodes(ProjectLink.self, $0) },
        "cart": { decodes(CartItem.self, $0) },
    ]

    static func decodes<T: Decodable>(_ type: T.Type, _ entry: Any) -> Bool {
        guard JSONSerialization.isValidJSONObject([entry]), let data = try? JSONSerialization.data(withJSONObject: entry, options: .fragmentsAllowed) else {
            return false
        }
        return (try? JSONDecoder().decode(T.self, from: data)) != nil
    }

    static func same(_ left: Any?, _ right: Any?) -> Bool {
        guard let left, let right else { return left == nil && right == nil }
        return (left as AnyObject).isEqual(right)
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

    static func newest(below folder: URL, limit: Int, skipping file: String?) -> [ProjectNode] {
        guard let walk = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var found: [ProjectNode] = []
        let base = folder.standardizedFileURL.path
        while !Task.isCancelled, let url = walk.nextObject() as? URL {
            let path = String(url.standardizedFileURL.path.dropFirst(base.count + 1))
            let node = node(url, path: path)
            guard !node.folder, node.modified != nil, path != file else { continue }
            found.append(node)
            if found.count > limit {
                found.sort { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
                found.removeLast()
            }
        }
        return found.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    public static func folders(below folder: URL) throws -> [SchemeFolder] {
        let urls: [URL]
        do {
            urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                               options: [.skipsHiddenFiles, .skipsPackageDescendants])
        } catch {
            throw ProjectFailure.unreadable
        }
        return try urls.map { node($0, path: $0.lastPathComponent) }
            .filter(\.folder)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .map { SchemeFolder(name: $0.name, children: try folders(below: $0.url)) }
    }

    static func free(_ name: String, in folder: URL) -> URL {
        let unique = FileName.unique((name as NSString).deletingPathExtension, ext: (name as NSString).pathExtension) {
            FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path)
        }
        return folder.appendingPathComponent(unique)
    }
}
