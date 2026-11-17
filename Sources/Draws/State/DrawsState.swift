import Foundation
import Observation
import Project

@MainActor
@Observable
public final class DrawsState {
    public static let zoomPercent = 100

    public let projects: ProjectsState
    public private(set) var projectID: String?
    public private(set) var editions: [Edition] = []
    public private(set) var clouded: [String] = []
    public private(set) var currentID: String?
    public var editor: EditorKind = .configurator
    public var tool: CanvasMode = .select
    public var underlay = true
    public private(set) var selectedSegment = 0
    public private(set) var hidden: Set<String> = []
    public private(set) var surveyChanged = false
    public private(set) var failure: ProjectFailure?
    @ObservationIgnored private let port: @MainActor () -> (any FolderBundlePort)?
    @ObservationIgnored private var held: Project?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var fetching: Task<Void, Never>?
    @ObservationIgnored private var taken: Set<String> = []
    @ObservationIgnored private var writing: [String: Task<Void, Never>] = [:]

    public init(projects: ProjectsState, port: @escaping @MainActor () -> (any FolderBundlePort)?) {
        self.projects = projects
        self.port = port
        let first = Edition(letter: EditionEngine.nextLetter(taken: []))
        editions = [first]
        currentID = first.id
    }

    public var project: Project? { projectID.flatMap { projects.project($0) } ?? held }

    public var current: Edition? { editions.first { $0.id == currentID } }

    public var others: [Edition] { editions.filter { $0.id != currentID } }

    public var segments: [Segment] { SegmentParser.parse(current?.segments ?? "") }

    public var total: Int { SegmentParser.total(segments) }

    public var selected: Segment? {
        let segments = segments
        return segments.indices.contains(selectedSegment) ? segments[selectedSegment] : nil
    }

    public var shorthand: String {
        get { current?.segments ?? "" }
        set { change { $0.segments = newValue } }
    }

    public var stage: Stage {
        get { current?.stage ?? .planning }
        set { change { $0.stage = newValue } }
    }

    public var variant: String {
        get { current?.variant ?? "" }
        set { change { $0.variant = newValue } }
    }

    public func segmentCount(of edition: Edition) -> Int {
        SegmentParser.parse(edition.segments).count
    }

    public func total(of edition: Edition) -> Int {
        SegmentParser.total(SegmentParser.parse(edition.segments))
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
        selectedSegment = 0
        taken = []
        clouded = []
        guard let project, let port = port() else {
            let first = Edition(letter: EditionEngine.nextLetter(taken: []))
            editions = [first]
            currentID = first.id
            return
        }
        editions = []
        currentID = nil
        loading = Task { [weak self] in
            var found: [Edition] = []
            var letters: Set<String> = []
            var cloud: [ProjectNode] = []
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
            self.taken = letters
            self.clouded = cloud.map { EditionEngine.letter($0.path) }.sorted()
            if found.isEmpty && cloud.isEmpty { found = [Edition(letter: EditionEngine.nextLetter(taken: letters))] }
            self.editions = EditionEngine.sorted(found)
            self.currentID = self.editions.last?.id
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
        if current == nil { currentID = editions.last?.id }
    }

    public func select(_ id: String) {
        guard editions.contains(where: { $0.id == id }) else { return }
        currentID = id
        selectedSegment = 0
    }

    public func add() {
        afterLoading { state in
            Edition(letter: state.nextLetter, stage: .planning, segments: "", variant: state.current?.variant ?? "A")
        }
    }

    public func clone(_ id: String) {
        afterLoading { state in
            guard let source = state.editions.first(where: { $0.id == id }) else { return nil }
            return Edition(letter: state.nextLetter, stage: source.stage, segments: source.segments, variant: source.variant)
        }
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
        selectedSegment = 0
        store(edition)
    }

    private func change(_ edit: (inout Edition) -> Void) {
        guard let index = editions.firstIndex(where: { $0.id == currentID }) else { return }
        var edition = editions[index]
        edit(&edition)
        guard edition != editions[index] else { return }
        editions[index] = edition
        if selectedSegment >= SegmentParser.parse(edition.segments).count { selectedSegment = 0 }
        store(edition)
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
