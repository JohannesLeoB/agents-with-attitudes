import Foundation
import Observation

@MainActor
@Observable
public final class ProjectsState {
    public static let recentLimit = 8

    public private(set) var projects: [Project] = []
    public var query = ""
    public var year: Int?
    public private(set) var selectedID: String?
    public private(set) var contributions: [ProjectContribution] = []
    public private(set) var recent: [String: [ProjectNode]] = [:]
    public private(set) var children: [String: [ProjectNode]] = [:]
    public private(set) var expanded: Set<String> = []
    public private(set) var loading = false
    public private(set) var unreadable = false
    public private(set) var failure: ProjectFailure?
    @ObservationIgnored private let connectors: @MainActor () -> [any ProjectConnectorPort]
    @ObservationIgnored private var detail: Task<Void, Never>?
    @ObservationIgnored private var nodes: [String: ProjectNode] = [:]

    public init(connectors: @escaping @MainActor () -> [any ProjectConnectorPort]) {
        self.connectors = connectors
    }

    public var connected: Bool { !connectors().isEmpty }

    public var visible: [Project] { ProjectListEngine.filter(projects, query: query, year: year) }

    public var years: [ProjectYear] { ProjectListEngine.years(projects) }

    public var selected: Project? { selectedID.flatMap { id in projects.first { $0.id == id } } }

    public var creator: (any ProjectConnectorPort)? { connectors().first }

    public func port(_ id: String) -> (any ProjectConnectorPort)? {
        connectors().first { $0.id == id }
    }

    public func reload() async {
        let ports = connectors()
        loading = true
        var lists: [[Project]] = []
        var failed = false
        for port in ports {
            do {
                lists.append(try await port.projects())
            } catch {
                failed = true
            }
        }
        projects = ProjectListEngine.merge(lists)
        unreadable = failed
        loading = false
        if let selectedID, !projects.contains(where: { $0.id == selectedID }) {
            select(nil)
        } else {
            refreshDetail()
        }
    }

    public func select(_ id: String?) {
        guard id != selectedID || id == nil else { return }
        selectedID = id
        expanded = []
        refreshDetail()
    }

    public func dismissFailure() {
        failure = nil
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
        guard children[node.id] == nil, let port = port(connector) else { return }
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
            select(project.id)
            return project
        } catch {
            failure = error as? ProjectFailure ?? .unwritable
            return nil
        }
    }

    public func add(folder path: String, connector: String) async -> Bool {
        guard let project = selected, let port = port(connector) else { return false }
        do {
            try await port.add(folder: path, in: project)
        } catch {
            failure = error as? ProjectFailure ?? .unwritable
            return false
        }
        refreshDetail()
        return true
    }

    public func place(_ files: [URL], as role: ProjectRole, connector: String) async -> Int {
        guard let project = selected, let port = port(connector) else { return 0 }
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
        return placed
    }

    private func refreshDetail() {
        detail?.cancel()
        let open = expanded.compactMap { nodes[$0] }
        contributions = []
        recent = [:]
        children = [:]
        guard let project = selected else { return }
        let ports = connectors().filter { project.connectors.contains($0.id) }
        detail = Task { [weak self] in
            for port in ports {
                guard let contribution = try? await port.contribution(to: project) else { continue }
                guard let self, !Task.isCancelled, self.selectedID == project.id else { return }
                self.contributions.append(contribution)
                await self.load(contribution.root, from: port)
                for node in open where !node.path.isEmpty {
                    await self.load(node, from: port)
                }
            }
            for port in ports {
                let found = (try? await port.recent(in: project, limit: Self.recentLimit)) ?? []
                guard let self, !Task.isCancelled, self.selectedID == project.id else { return }
                self.recent[port.id] = found
            }
        }
    }

    private func load(_ node: ProjectNode, from port: any ProjectConnectorPort) async {
        let project = selectedID
        let found = (try? await port.children(of: node)) ?? []
        guard selectedID == project else { return }
        for child in found { nodes[child.id] = child }
        children[node.id] = found
    }
}
