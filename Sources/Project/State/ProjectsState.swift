import Foundation
import Observation

public enum ProjectCard: Hashable, Sendable {
    case project(String)
    case create

    public var id: String {
        switch self {
        case .project(let id): id
        case .create: "create"
        }
    }
}

@MainActor
@Observable
public final class ProjectsState {
    public static let recentLimit = 8

    public private(set) var projects: [Project] = []
    public var query = ""
    public var category: ProjectCategory = .active {
        didSet { chosenFacet = nil }
    }
    public var order: ProjectOrder {
        didSet {
            orderStore.save(order)
            if oldValue.group != order.group { chosenFacet = nil }
        }
    }
    public private(set) var customOrder: [String]
    private var chosenFacet: String?
    public private(set) var creating: ProjectStart?
    public private(set) var parentID: String?
    public private(set) var archivedID: String?
    public private(set) var archivedAt = Date.distantPast
    public private(set) var phased: PhaseChange?
    public private(set) var selectedID: String?
    public private(set) var open: [ProjectCard] = []
    public private(set) var pinned: Set<String> = []
    public var overview = false
    public var overviewHot: String?
    public var layout = ProjectArrangement.rows
    public var searching = false
    public var editing = false
    public private(set) var latest: [String: ProjectNode] = [:]
    public private(set) var contributions: [ProjectContribution] = []
    public private(set) var recent: [String: [ProjectNode]] = [:]
    public private(set) var children: [String: [ProjectNode]] = [:]
    public private(set) var expanded: Set<String> = []
    public private(set) var loading = false
    public private(set) var loaded = false
    public private(set) var promoting = false
    @ObservationIgnored private var generation = 0
    public private(set) var unreadable = false
    public private(set) var detailFailed = false
    public private(set) var failure: ProjectFailure?
    public private(set) var stuck: Set<String> = []
    @ObservationIgnored private var fetched: Set<String> = []
    @ObservationIgnored private let connectors: @MainActor () -> [any ProjectConnectorPort]
    @ObservationIgnored private var detail: Task<Void, Never>?
    @ObservationIgnored private var nodes: [String: ProjectNode] = [:]
    @ObservationIgnored private var asked: [String: Date?] = [:]
    @ObservationIgnored private let orderStore: ProjectOrderStore
    @ObservationIgnored public var needs: @MainActor () -> [String] = { [] }

    public init(connectors: @escaping @MainActor () -> [any ProjectConnectorPort], orderStore: ProjectOrderStore = ProjectOrderStore()) {
        self.connectors = connectors
        self.orderStore = orderStore
        order = orderStore.order()
        customOrder = orderStore.customOrder()
    }

    public var facet: String? {
        get { order.group.facets ? chosenFacet : nil }
        set { chosenFacet = newValue }
    }

    public var visible: [Project] {
        if let facet { return ProjectListEngine.filter(projects, query: query, facet: facet, by: order.group) }
        return ProjectListEngine.filter(projects, query: query, category: category, needs: needs())
    }

    public func count(_ category: ProjectCategory) -> Int {
        ProjectListEngine.filter(projects, query: query, category: category, needs: needs()).count
    }

    public func count(facet: String) -> Int {
        ProjectListEngine.filter(projects, query: query, facet: facet, by: order.group).count
    }

    public func facets(known: [String]) -> [String] {
        order.group.facets ? ProjectListEngine.facets(projects, known: known, by: order.group) : []
    }

    public func sort(by sort: ProjectSort) {
        if sort == .custom, order.sort != .custom, customOrder.isEmpty {
            keep(ProjectListEngine.sorted(projects, by: order.sort, customOrder: customOrder).map(\.id))
        }
        order.sort = sort
    }

    public func move(_ id: String, to target: String, after: Bool) {
        guard id != target else { return }
        var list = ProjectListEngine.sorted(projects, by: order.sort, customOrder: customOrder).map(\.id)
        list.removeAll { $0 == id }
        guard let index = list.firstIndex(of: target) else { return }
        list.insert(id, at: after ? index + 1 : index)
        keep(list)
        order.sort = .custom
    }

    public func drop(_ id: String, on target: String, after: Bool) async {
        guard id != target, let dragged = project(id), let goal = project(target) else { return }
        let group = order.group
        let value = ProjectListEngine.value(goal, by: group)
        guard group.facets, ProjectListEngine.value(dragged, by: group) != value else {
            move(id, to: target, after: after)
            return
        }
        if order.sort == .custom { move(id, to: target, after: after) }
        await assign(id, value)
    }

    public func assign(_ id: String, _ value: String) async {
        switch order.group {
        case .phase: await setPhase(id, value)
        case .kind: await change(id) { $0.kind = value }
        case .none, .customer: break
        }
    }

    private func keep(_ list: [String]) {
        customOrder = list
        orderStore.save(customOrder: list)
    }

    public var front: ProjectCard? { open.last }

    public var groups: [ProjectGroup] {
        ProjectListEngine.arranged(visible, order: order, customOrder: customOrder)
    }

    public func project(_ id: String) -> Project? {
        projects.first { $0.id == id }
    }

    public var selected: Project? { selectedID.flatMap { id in projects.first { $0.id == id } } }

    public var creator: (any FolderBundlePort)? { connectors().lazy.compactMap { $0 as? any FolderBundlePort }.first }

    public func folderPort(_ connector: String) -> (any FolderBundlePort)? {
        connectors().first { $0.connector == connector } as? any FolderBundlePort
    }

    private func folderPort(for project: Project) -> (any FolderBundlePort)? {
        project.connectors.lazy.compactMap { self.folderPort($0) }.first
    }

    public func loadIfNeeded() async {
        guard !loaded, !loading else { return }
        await reload()
    }

    public func reload() async {
        generation += 1
        let run = generation
        let ports = connectors()
        loading = true
        var lists: [[Project]] = []
        var failed = false
        for port in ports {
            do {
                lists.append(try await port.projects())
            } catch {
                failed = true
                lists.append(projects.filter { $0.connectors.contains(port.connector) })
            }
        }
        guard run == generation else { return }
        loaded = true
        projects = ProjectListEngine.merge(lists)
        unreadable = failed
        loading = false
        let known = Set(projects.map(\.id))
        open.removeAll { card in
            if case .project(let id) = card { return !known.contains(id) }
            return false
        }
        pinned.formIntersection(known)
        if open.isEmpty { overview = false }
        let before = selectedID
        settle()
        if selectedID == before { refreshDetail() }
    }

    public func select(_ id: String, pin: Bool = false) {
        open.removeAll { card in
            if case .project(let other) = card { return other != id && !pinned.contains(other) }
            return false
        }
        if pin { pinned.insert(id) }
        bring(.project(id))
    }

    public func pin(_ id: String) {
        pinned.insert(id)
    }

    public func bring(_ card: ProjectCard) {
        open.removeAll { $0 == card }
        open.append(card)
        settle()
    }

    public func close(_ card: ProjectCard) {
        open.removeAll { $0 == card }
        if case .project(let id) = card { pinned.remove(id) }
        if card == .create {
            creating = nil
            parentID = nil
        }
        if open.isEmpty { overview = false }
        overviewHot = nil
        settle()
    }

    public func loadLatest(_ id: String) async {
        guard let project = project(id) else { return }
        if let stamp = asked[id], stamp == project.modified { return }
        guard let port = folderPort(for: project), let found = try? await port.recent(in: project, limit: 1) else { return }
        asked[id] = project.modified
        latest[id] = found.first
    }

    public func folder(of id: String) async -> URL? {
        guard let project = project(id) else {
            failure = .unknownProject
            return nil
        }
        guard let port = folderPort(for: project) else {
            failure = .noRoot
            return nil
        }
        do {
            return try await port.folder(of: project)
        } catch {
            failure = error as? ProjectFailure ?? .unreadable
            return nil
        }
    }

    public func failFolder() {
        failure = .unreadable
    }

    private func settle() {
        if let hot = overviewHot, !open.contains(where: { $0.id == hot }) { overviewHot = nil }
        let id: String? = if case .project(let id) = open.last { id } else { nil }
        guard id != selectedID else { return }
        selectedID = id
        expanded = []
        editing = false
        refreshDetail()
    }

    public func dismissFailure() {
        failure = nil
    }

    public func start(_ start: ProjectStart, parent: String? = nil) {
        failure = nil
        parentID = parent
        creating = start
        overview = false
        bring(.create)
    }

    @discardableResult
    public func change(_ id: String, _ edit: (inout ProjectFacts) -> Void) async -> Bool {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return false }
        let before = projects[index]
        guard before.factsLoaded else {
            failure = .factsUnreadable
            return false
        }
        var after = before
        edit(&after.facts)
        guard after.facts != before.facts else { return true }
        guard let port = connectors().first(where: { before.connectors.contains($0.connector) }) else {
            failure = .noRoot
            return false
        }
        projects[index] = after
        do {
            try await port.write(after.facts, to: before)
            return true
        } catch {
            if let current = projects.firstIndex(where: { $0.id == id }) { projects[current] = before }
            failure = error as? ProjectFailure ?? .unwritable
            return false
        }
    }

    public func archive(_ id: String) async {
        guard await change(id, { $0.archived = true }) else { return }
        archivedID = id
        archivedAt = Date()
    }

    public func setPhase(_ id: String, _ phase: String) async {
        guard let before = project(id)?.facts.phase, before != phase else { return }
        guard await change(id, { $0.phase = phase }) else { return }
        phased = PhaseChange(project: id, before: before, after: phase, at: Date())
    }

    public func undoPhase() async {
        guard let done = phased else { return }
        phased = nil
        await change(done.project) { $0.phase = done.before }
    }

    public func dismissPhase() {
        phased = nil
    }

    public func undoArchive() async {
        guard let id = archivedID else { return }
        archivedID = nil
        await change(id) { $0.archived = false }
    }

    public func dismissArchive() {
        archivedID = nil
    }

    public func promote(_ id: String) async {
        guard !promoting else { return }
        guard let lead = project(id), let port = folderPort(for: lead) else {
            failure = .noRoot
            return
        }
        promoting = true
        defer { promoting = false }
        do {
            let made = try await port.promote(lead, year: Calendar.current.component(.year, from: Date()), among: projects)
            await reload()
            select(made.id, pin: true)
        } catch {
            await reload()
            failure = error as? ProjectFailure ?? .unwritable
        }
    }

    public func expandedChildren(of node: ProjectNode) -> [ProjectNode]? {
        expanded.contains(node.id) ? children[node.id] : nil
    }

    public func toggle(_ node: ProjectNode, connector: String) {
        if expanded.contains(node.id) {
            expanded.remove(node.id)
            return
        }
        expanded.insert(node.id)
        guard children[node.id] == nil, let port = folderPort(connector) else { return }
        Task { await load(node, from: port) }
    }

    public func proposal(_ draft: ProjectDraft) -> Result<ProjectProposal, ProjectFailure> {
        guard let creator else { return .failure(.noRoot) }
        do {
            return .success(try creator.proposal(for: draft, among: projects))
        } catch {
            return .failure(error as? ProjectFailure ?? .unwritable)
        }
    }

    public func create(_ draft: ProjectDraft) async -> Project? {
        guard let creator else {
            failure = .noRoot
            return nil
        }
        do {
            let project = try await creator.create(draft, among: projects)
            await reload()
            category = project.lead ? .leads : .active
            select(project.id, pin: true)
            return project
        } catch {
            failure = error as? ProjectFailure ?? .unwritable
            return nil
        }
    }

    public func add(folder path: String, connector: String) async -> Bool {
        guard let project = selected, let port = folderPort(connector) else { return false }
        do {
            try await port.add(folder: path, in: project)
        } catch {
            failure = error as? ProjectFailure ?? .unwritable
            return false
        }
        refreshDetail()
        return true
    }

    public func add(folders paths: [String], connector: String) async {
        guard let project = selected, let port = folderPort(connector) else { return }
        for path in paths {
            do {
                try await port.add(folder: path, in: project)
            } catch {
                failure = error as? ProjectFailure ?? .unwritable
                break
            }
        }
        refreshDetail()
    }

    public func place(_ files: [URL], as role: ProjectRole, connector: String) async {
        guard let project = selected, let port = folderPort(connector) else { return }
        var placed = 0
        for file in files {
            do {
                _ = try await port.place(file, as: role, in: project)
                placed += 1
            } catch {
                failure = error as? ProjectFailure ?? .unwritable
            }
        }
        if placed > 0 { refreshDetail() }
    }

    public func place(_ file: URL, as role: ProjectRole, into id: String) async throws -> URL {
        guard let project = project(id) else { throw ProjectFailure.unknownProject }
        guard let port = folderPort(for: project) else { throw ProjectFailure.noRoot }
        let placed = try await port.place(file, as: role, in: project)
        if selectedID == id { refreshDetail() }
        return placed
    }

    public func place(_ data: Data, named name: String, as role: ProjectRole, into id: String) async throws -> URL {
        guard let project = project(id) else { throw ProjectFailure.unknownProject }
        guard let port = folderPort(for: project) else { throw ProjectFailure.noRoot }
        let placed = try await port.place(data, named: name, as: role, in: project)
        if selectedID == id { refreshDetail() }
        return placed
    }

    private func refreshDetail() {
        detail?.cancel()
        let open = expanded.compactMap { nodes[$0] }
        contributions = []
        recent = [:]
        children = [:]
        detailFailed = false
        guard let project = selected else { return }
        let ports = connectors().filter { project.connectors.contains($0.connector) }
        detail = Task { [weak self] in
            for port in ports {
                let contribution: ProjectContribution
                do {
                    contribution = try await port.contribution(to: project)
                } catch {
                    guard let self, !Task.isCancelled, self.selectedID == project.id else { return }
                    self.detailFailed = true
                    continue
                }
                guard let self, !Task.isCancelled, self.selectedID == project.id else { return }
                self.contributions.append(contribution)
                guard case .folder(let folder) = contribution, let port = port as? any FolderBundlePort else { continue }
                await self.load(folder.root, from: port)
                for node in open where !node.path.isEmpty {
                    await self.load(node, from: port)
                }
            }
            for port in ports {
                guard let port = port as? any FolderBundlePort else { continue }
                let found: [ProjectNode]
                do {
                    found = try await port.recent(in: project, limit: Self.recentLimit)
                } catch {
                    guard let self, !Task.isCancelled, self.selectedID == project.id else { return }
                    self.detailFailed = true
                    continue
                }
                guard let self, !Task.isCancelled, self.selectedID == project.id else { return }
                self.recent[port.connector] = found
            }
            guard let self, project.factsStatus == .cloud, !self.fetched.contains(project.id) else { return }
            self.fetched.insert(project.id)
            for port in ports {
                guard let port = port as? any FolderBundlePort else { continue }
                await port.downloadFacts(of: project)
            }
            guard !Task.isCancelled, self.selectedID == project.id else { return }
            await self.reload()
            if self.project(project.id)?.factsStatus == .cloud {
                self.stuck.insert(project.id)
            } else {
                self.stuck.remove(project.id)
                self.fetched.remove(project.id)
            }
        }
    }

    public func retryFacts(_ id: String) {
        stuck.remove(id)
        fetched.remove(id)
        if selectedID == id { refreshDetail() }
    }

    private func load(_ node: ProjectNode, from port: any FolderBundlePort) async {
        let project = selectedID
        let found: [ProjectNode]
        do {
            found = try await port.children(of: node)
        } catch {
            if selectedID == project { detailFailed = true }
            return
        }
        guard selectedID == project else { return }
        for child in found { nodes[child.id] = child }
        children[node.id] = found
    }
}
