import Foundation
import Observation
import Project

@MainActor
@Observable
public final class DrawsState {
    public static let zoomPercent = 100

    public let projects: ProjectsState
    public let setup: DrawingSetup
    public private(set) var projectID: String?
    public private(set) var editions: [Edition] = []
    public private(set) var clouded: [String] = []
    public private(set) var currentID: String?
    public var editor: EditorKind = .configurator
    public var tool: CanvasMode = .select
    public var underlay = true
    public var planMode: PlanMode = .sheet
    public private(set) var compareID: String?
    public internal(set) var selectedZone = 0
    public internal(set) var selectedSegment = 0
    public private(set) var hidden: Set<String> = []
    public private(set) var surveyChanged = false
    public internal(set) var failure: ProjectFailure?
    public private(set) var projectFolder: URL?
    public private(set) var rolePath: String?
    public private(set) var photo: Data?
    public internal(set) var filed: FiledPlan?
    @ObservationIgnored let port: @MainActor () -> (any FolderBundlePort)?
    @ObservationIgnored private var held: Project?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var fetching: Task<Void, Never>?
    @ObservationIgnored private var picturing: Task<Void, Never>?
    @ObservationIgnored private var pictured: String?
    @ObservationIgnored private var taken: Set<String> = []
    @ObservationIgnored private var writing: [String: Task<Void, Never>] = [:]

    public init(projects: ProjectsState, setup: DrawingSetup, port: @escaping @MainActor () -> (any FolderBundlePort)?) {
        self.projects = projects
        self.setup = setup
        self.port = port
        let first = Edition(letter: EditionEngine.nextLetter(taken: []))
        editions = [first]
        currentID = first.id
    }

    public var project: Project? { projectID.flatMap { projects.project($0) } ?? held }

    public var current: Edition? { editions.first { $0.id == currentID } }

    public var others: [Edition] { editions.filter { $0.id != currentID } }

    public var zones: [Zone] { current?.zones ?? [] }

    public var zone: Zone? {
        let zones = zones
        return zones.indices.contains(selectedZone) ? zones[selectedZone] : nil
    }

    public var segments: [Segment] { zone?.parsed ?? [] }

    public var total: Int { SegmentParser.total(segments) }

    public var selected: Segment? {
        let segments = segments
        return segments.indices.contains(selectedSegment) ? segments[selectedSegment] : nil
    }

    public var compartments: [Compartment] { zone?.compartments(at: selectedSegment) ?? [] }

    public var shorthand: String {
        get { zone?.segments ?? "" }
        set { changeZone { $0.segments = newValue } }
    }

    public var zoneName: String {
        get { zone?.name ?? "" }
        set { changeZone { $0.name = newValue } }
    }

    public var stage: Stage {
        get { current?.stage ?? .planning }
        set { change { $0.stage = newValue } }
    }

    public var variant: String {
        get { current?.variant ?? "" }
        set { change { $0.variant = newValue } }
    }

    public var room: Room { current?.room ?? Room() }

    public var compared: Edition? {
        let others = others
        if let chosen = others.first(where: { $0.id == compareID }) { return chosen }
        guard let current else { return others.last }
        return others.last { EditionEngine.precedes($0, current) } ?? others.first
    }

    public var changes: [Int: ZoneChange] {
        guard let current, let compared else { return [:] }
        return PlanEngine.changes(from: compared, to: current)
    }

    public var planScale: Int? { current.flatMap { PlanEngine.scale($0, setup: setup) } }

    public var filedNote: String? { filed?.edition.id == currentID ? filed?.label : nil }

    public var filedFile: URL? { filed?.edition == current ? filed?.url : nil }

    public func segmentCount(of edition: Edition) -> Int {
        edition.segments.count
    }

    public func total(of edition: Edition) -> Int {
        edition.total
    }

    public func choose(project id: String?) {
        guard id != projectID else { return }
        projectID = id
        held = id.flatMap { projects.project($0) }
        load()
    }

    public func load() {
        loading?.cancel()
        fetching?.cancel()
        selectedZone = 0
        selectedSegment = 0
        compareID = nil
        taken = []
        clouded = []
        filed = nil
        projectFolder = nil
        rolePath = nil
        pictured = nil
        guard let project, let port = port() else {
            let first = Edition(letter: EditionEngine.nextLetter(taken: []))
            editions = [first]
            currentID = first.id
            picture()
            return
        }
        editions = []
        currentID = nil
        picture()
        loading = Task { [weak self] in
            var found: [Edition] = []
            var letters: Set<String> = []
            var cloud: [ProjectNode] = []
            let contribution = try? await port.contribution(to: project)
            let files = (try? await port.entries(at: EditionEngine.folder, in: project)) ?? []
            for file in files where file.url.pathExtension == "json" && !file.folder {
                letters.insert(EditionEngine.letter(file.path))
                if file.cloud {
                    cloud.append(file)
                    continue
                }
                guard let data = try? await port.read(file.path, in: project),
                      let edition = try? JSONDecoder().decode(Edition.self, from: data) else { continue }
                found.append(edition)
            }
            guard let self, !Task.isCancelled, self.projectID == project.id else { return }
            if case .folder(let folder) = contribution {
                self.projectFolder = folder.root.url
                self.rolePath = folder.roles[.presentation]
            }
            self.taken = letters
            self.clouded = cloud.map { EditionEngine.letter($0.path) }.sorted()
            if found.isEmpty && cloud.isEmpty { found = [Edition(letter: EditionEngine.nextLetter(taken: letters))] }
            self.editions = EditionEngine.sorted(found)
            self.currentID = self.editions.last?.id
            self.picture()
            guard !cloud.isEmpty else { return }
            self.fetching = Task { [weak self] in
                for file in cloud {
                    await port.download(file.path, in: project)
                    let data = try? await port.read(file.path, in: project)
                    guard let self, !Task.isCancelled, self.projectID == project.id else { return }
                    self.arrive(EditionEngine.letter(file.path), data: data)
                }
            }
        }
    }

    private func arrive(_ letter: String, data: Data?) {
        guard let data else { return }
        clouded.removeAll { $0 == letter }
        guard let edition = try? JSONDecoder().decode(Edition.self, from: data),
              !editions.contains(where: { $0.letter == edition.letter }) else { return }
        editions = EditionEngine.sorted(editions + [edition])
        if current == nil {
            currentID = editions.last?.id
            picture()
        }
    }

    public func select(_ id: String) {
        guard editions.contains(where: { $0.id == id }) else { return }
        currentID = id
        selectedZone = 0
        selectedSegment = 0
        if compareID == id { compareID = nil }
        picture()
    }

    public func add() {
        afterLoading { state in
            Edition(letter: state.nextLetter, stage: .planning, variant: state.current?.variant ?? "A")
        }
    }

    public func clone(_ id: String) {
        afterLoading { state in
            state.editions.first { $0.id == id }.map { $0.copy(as: state.nextLetter) }
        }
    }

    public func compare(with id: String) {
        compareID = id
    }

    public func selectZone(_ index: Int) {
        guard zones.indices.contains(index) else { return }
        selectedZone = index
        selectedSegment = 0
    }

    public func selectSegment(_ index: Int) {
        selectedSegment = index
    }

    public func isHidden(_ layer: EditorLayer) -> Bool {
        hidden.contains(layer.id)
    }

    public func toggle(_ layer: EditorLayer) {
        if hidden.contains(layer.id) { hidden.remove(layer.id) } else { hidden.insert(layer.id) }
    }

    public func dismissFailure() {
        failure = nil
    }

    private var nextLetter: String {
        EditionEngine.nextLetter(taken: taken.union(editions.map(\.letter)))
    }

    private func afterLoading(_ make: @escaping @MainActor (DrawsState) -> Edition?) {
        let pending = loading
        let project = projectID
        Task { [weak self] in
            await pending?.value
            guard let self, self.projectID == project, let made = make(self) else { return }
            self.insert(made)
        }
    }

    private func insert(_ edition: Edition) {
        editions = EditionEngine.sorted(editions + [edition])
        currentID = edition.id
        selectedZone = 0
        selectedSegment = 0
        store(edition)
        picture()
    }

    func change(_ edit: (inout Edition) -> Void) {
        guard let index = editions.firstIndex(where: { $0.id == currentID }) else { return }
        var edition = editions[index]
        edit(&edition)
        guard edition != editions[index] else { return }
        let photo = editions[index].room.photo
        editions[index] = edition
        if selectedZone >= edition.zones.count { selectedZone = max(0, edition.zones.count - 1) }
        if selectedSegment >= zone.map(\.parsed.count) ?? 0 { selectedSegment = 0 }
        store(edition)
        if edition.room.photo != photo { picture() }
    }

    func changeZone(_ edit: (inout Zone) -> Void) {
        let index = selectedZone
        change { edition in
            guard edition.zones.indices.contains(index) else { return }
            edit(&edition.zones[index])
        }
    }

    func picture() {
        let path = current?.room.photo ?? ""
        guard path != pictured else { return }
        pictured = path
        picturing?.cancel()
        photo = nil
        guard !path.isEmpty else { return }
        let project = project
        let port = port()
        picturing = Task { [weak self] in
            let data: Data?
            if path.hasPrefix("/") {
                data = await Task.detached { try? Data(contentsOf: URL(fileURLWithPath: path)) }.value
            } else if let project, let port {
                data = try? await port.read(path, in: project)
            } else {
                data = nil
            }
            guard let self, !Task.isCancelled, self.pictured == path else { return }
            self.photo = data
        }
    }

    private func store(_ edition: Edition) {
        guard projectID != nil else { return }
        guard let project, let port = port() else {
            failure = .noRoot
            return
        }
        guard let data = try? JSONEncoder().encode(edition) else { return }
        let previous = writing[edition.letter]
        writing[edition.letter] = Task { [weak self] in
            await previous?.value
            do {
                try await port.write(data, to: EditionEngine.path(edition.letter), in: project)
            } catch {
                self?.failure = error as? ProjectFailure ?? .unwritable
            }
        }
    }
}
