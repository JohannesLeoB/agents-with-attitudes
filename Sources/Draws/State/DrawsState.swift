import Foundation
import Observation
import Project

@MainActor
@Observable
public final class DrawsState {
    public let projects: ProjectsState
    public let setup: DrawingSetup
    @ObservationIgnored public var packs = DrawingPacks.empty
    public private(set) var style: DrawingStyle?
    public private(set) var layout: String?
    public private(set) var projectID: String?
    public private(set) var variants: [Variant] = []
    public private(set) var currentID: String?
    public var editor: EditorKind = .configurator
    public var tool: CanvasMode = .select
    /// The pen's width on screen in points when drawn; kept in world units with the line.
    public var penWidth = 2.5
    public var sketchSnap = SketchSnapping()
    public var selection: String?
    public var symbol: String?
    public var boardPage: String?
    public var editingMaster: String?
    public internal(set) var ownMasters: [Master]?
    public var underlay = true
    /// Variants side by side, when the comparison editor shows no drawings laid on each other.
    public var comparing: Bool { editor == .compare && overlay == nil }
    /// Two drawings laid on each other on the plan desk; nil while the plan itself is shown.
    public var overlay: SheetOverlay?
    public private(set) var compareID: String?
    /// The user's inks for the two states laid on each other.
    public var compareInks = CompareInks() {
        didSet { if compareInks != oldValue { keepCompareInks(compareInks) } }
    }
    public internal(set) var selectedZone = 0
    public internal(set) var selectedSegment = 0
    public private(set) var hidden: Set<String> = []
    public private(set) var hiddenParts: Set<String> = []
    public internal(set) var failure: DrawsFailure? {
        didSet { if failure != nil { failureSerial += 1 } }
    }
    public private(set) var failureSerial = 0
    public internal(set) var filing = false
    public private(set) var unreadable = 0
    public private(set) var projectFolder: URL?
    public private(set) var rolePath: String?
    public private(set) var photo: Data?
    public private(set) var underlayData: Data?
    public internal(set) var filed: FiledPlan?
    public var searchingProjects = false
    /// The last folder the user chose is not a known project.
    public var unknownFolder = false
    public var projectQuery = ""
    @ObservationIgnored public var linksProjects: @MainActor () -> Bool = { false }
    @ObservationIgnored public var recentProjectIDs: @MainActor () -> [String] = { [] }
    @ObservationIgnored public var notedProject: @MainActor (String) -> Void = { _ in }
    /// Opens the folder scheme in the settings, where the filing roles are set.
    @ObservationIgnored public var openFolderScheme: @MainActor () -> Void = {}
    @ObservationIgnored public var keepCompareInks: @MainActor (CompareInks) -> Void = { _ in }
    @ObservationIgnored public var library: @MainActor () -> [LibraryCabinet] = { [] }
    @ObservationIgnored public var templatesFolder: @MainActor () -> URL? = { nil }
    @ObservationIgnored public var company: @MainActor () -> String = { "" }
    @ObservationIgnored public var findPictures: @MainActor (String) -> [BoardFind] = { _ in [] }
    /// Asks the estimator for a price of a written-out kitchen and its cabinet count, without recording anything.
    @ObservationIgnored public var guessPrice: @MainActor (String, Int) async -> PriceGuess? = { _, _ in nil }
    /// Folder in the app's own store that keeps work without a project, one file per work.
    @ObservationIgnored public var draftFolder: URL?
    /// Where edited masters stay when no company templates folder is chosen.
    @ObservationIgnored public var mastersFallback: URL?
    public internal(set) var draftName = ""
    public internal(set) var works: [DraftWork] = []
    /// Which shelf the files tab shows; empty shows all.
    public var filesShelf = ""
    @ObservationIgnored public weak var undoManager: UndoManager?
    @ObservationIgnored let port: @MainActor () -> (any FolderBundlePort)?
    @ObservationIgnored var lastEdit: String?
    @ObservationIgnored var wantedVariant: String?
    @ObservationIgnored var wantedProject: String?
    /// Cabinets and materials the user added, and the file they are kept in.
    public internal(set) var own = OwnLibrary()
    @ObservationIgnored public var ownFile: URL? {
        didSet { own = ownFile.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(OwnLibrary.self, from: $0) } ?? OwnLibrary() }
    }
    @ObservationIgnored private var figures: [FigureKey: [Face2D]] = [:]
    @ObservationIgnored private var held: Project?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var fetching: Task<Void, Never>?
    @ObservationIgnored private var picturing: Task<Void, Never>?
    @ObservationIgnored private var pictured: String?
    @ObservationIgnored private var underlaying: Task<Void, Never>?
    @ObservationIgnored private var underlaid: String?
    @ObservationIgnored private var taken: Set<String> = []
    @ObservationIgnored private var listed = true
    @ObservationIgnored private var typing: (variant: String, base: Zone, written: Zone)?
    @ObservationIgnored private var writing: [String: Task<Void, Never>] = [:]

    public init(projects: ProjectsState, setup: DrawingSetup, port: @escaping @MainActor () -> (any FolderBundlePort)?) {
        self.projects = projects
        self.setup = setup
        self.port = port
        sketchSnap = SketchSnapping(endpoints: true, angleStep: setup.sketch.angleStep, lengthStep: setup.sketch.lengthStep)
        let first = Variant(letter: VariantEngine.nextLetter(taken: []))
        variants = [first]
        currentID = first.id
    }

    public var project: Project? { projectID.flatMap { projects.project($0) } ?? held }

    public var current: Variant? { variants.first { $0.id == currentID } }

    public var others: [Variant] { variants.filter { $0.id != currentID } }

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
        set {
            guard let zone, let currentID else { return }
            let base = typing.flatMap { $0.variant == currentID && $0.written == zone ? $0.base : nil } ?? zone
            var next = base
            next.retype(newValue)
            changeZone(key: "segments") { $0 = next }
            typing = self.zone.map { (variant: currentID, base: base, written: $0) }
        }
    }

    public var zoneName: String {
        get { zone?.name ?? "" }
        set { changeZone(key: "name") { $0.name = newValue } }
    }

    public var stage: Stage {
        get { current?.stage ?? .planning }
        set { change { $0.stage = newValue } }
    }

    public var room: Room { current?.room ?? Room() }

    public var compared: Variant? {
        let others = others
        if let chosen = others.first(where: { $0.id == compareID }) { return chosen }
        guard let current else { return others.last }
        return others.last { VariantEngine.precedes($0, current) } ?? others.first
    }

    public var changes: [Int: ZoneChange] {
        guard let current, let compared else { return [:] }
        return PlanEngine.changes(from: compared, to: current)
    }

    public var planScale: Int? { current.flatMap { PlanEngine.scale($0, setup: setup, packs: packs, library: library(), layout: layout) } }

    public var planGap: PlanGap? {
        guard setup.sheet.drawable, packs.drawable else { return .noSheet }
        return current.map { PlanEngine.drawnZones($0).isEmpty } == false ? nil : .noZone
    }

    public var planReady: Bool { planGap == nil }

    public var filedNote: String? { filed?.variant.id == currentID ? filed?.label : nil }

    public var filedFile: URL? {
        guard let filed, filed.variant == current, filed.style == style, filed.layout == layout else { return nil }
        return filed.url
    }

    public func choose(project id: String?) {
        searchingProjects = false
        projectQuery = ""
        if let id { notedProject(id) }
        guard id != projectID else { return }
        projectID = id
        held = id.flatMap { projects.project($0) }
        load()
    }

    public var recentProjects: [Project] { recentProjectIDs().compactMap { projects.project($0) } }

    public var foundProjects: [Project] {
        let query = projectQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return recentProjects }
        return ProjectListEngine.filter(projects.projects, query: query, category: .active)
    }

    /// The variant to show after loading: the one the user left open, else the newest.
    private func startVariant() -> String? {
        defer { wantedVariant = nil }
        if let wantedVariant, variants.contains(where: { $0.id == wantedVariant }) { return wantedVariant }
        return variants.last?.id
    }

    public func followFolders() {
        if let wanted = wantedProject, projects.project(wanted) != nil {
            wantedProject = nil
            return choose(project: wanted)
        }
        guard let projectID else { return load() }
        if projects.project(projectID) == nil {
            choose(project: nil)
        } else {
            held = projects.project(projectID)
            load()
        }
    }

    @discardableResult
    public func choose(folder url: URL) -> Bool {
        let name = url.standardizedFileURL.lastPathComponent
        guard let project = projects.projects.first(where: { $0.id == name || $0.id.hasSuffix(FolderSchemeEngine.separator + name) })
        else { return false }
        choose(project: project.id)
        return true
    }


    public func load() {
        loading?.cancel()
        fetching?.cancel()
        undoManager?.removeAllActions(withTarget: self)
        lastEdit = nil
        hiddenParts = []
        selectedZone = 0
        selectedSegment = 0
        compareID = nil
        failure = nil
        unreadable = 0
        taken = []
        listed = true
        filed = nil
        projectFolder = nil
        rolePath = nil
        pictured = nil
        underlaid = nil
        guard let project, let port = port() else {
            if draftName.isEmpty { draftName = listWorks().first?.id ?? "" }
            let kept = draftFile.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([Variant].self, from: $0) } ?? []
            variants = kept.isEmpty ? [Variant(letter: VariantEngine.nextLetter(taken: []))] : VariantEngine.sorted(kept)
            currentID = startVariant()
            picture()
            return
        }
        variants = []
        currentID = nil
        listed = false
        picture()
        loading = Task { [weak self] in
            var found: [Variant] = []
            var letters: Set<String> = []
            var cloud: [ProjectNode] = []
            var skipped = 0
            let contribution = try? await port.contribution(to: project)
            let files: [ProjectNode]
            do { files = try await port.entries(at: VariantEngine.folder, in: project) } catch {
                guard let self, !Task.isCancelled, self.projectID == project.id else { return }
                self.failure = .folder(error as? ProjectFailure ?? .unreadable)
                return
            }
            for file in files where file.url.pathExtension == "json" && !file.folder {
                letters.insert(VariantEngine.letter(file.path))
                if file.cloud {
                    cloud.append(file)
                    continue
                }
                guard let data = try? await port.read(file.path, in: project),
                      let variant = try? JSONDecoder().decode(Variant.self, from: data) else {
                    skipped += 1
                    continue
                }
                found.append(variant)
            }
            guard let self, !Task.isCancelled, self.projectID == project.id else { return }
            if case .folder(let folder) = contribution {
                self.projectFolder = folder.root.url
                self.rolePath = folder.roles[.presentation]
            }
            self.taken = letters
            self.listed = true
            self.unreadable = skipped
            if skipped > 0 { self.failure = .folder(.unreadable) }
            if found.isEmpty && cloud.isEmpty { found = [Variant(letter: VariantEngine.nextLetter(taken: letters))] }
            self.variants = VariantEngine.sorted(found)
            self.currentID = self.startVariant()
            self.picture()
            guard !cloud.isEmpty else { return }
            self.fetching = Task { [weak self] in
                for file in cloud {
                    await port.download(file.path, in: project)
                    let data = try? await port.read(file.path, in: project)
                    guard let self, !Task.isCancelled, self.projectID == project.id else { return }
                    self.arrive(data: data)
                }
            }
        }
    }

    private func arrive(data: Data?) {
        guard let data, let variant = try? JSONDecoder().decode(Variant.self, from: data) else {
            unreadable += 1
            failure = .folder(.unreadable)
            return
        }
        guard !variants.contains(where: { $0.letter == variant.letter }) else { return }
        variants = VariantEngine.sorted(variants + [variant])
        if current == nil {
            currentID = variants.last?.id
            picture()
        }
    }

    public func select(_ id: String) {
        guard variants.contains(where: { $0.id == id }) else { return }
        currentID = id
        lastEdit = nil
        selectedZone = 0
        selectedSegment = 0
        if compareID == id { compareID = nil }
        picture()
    }

    public func add() {
        afterLoading { state in
            Variant(letter: state.nextLetter, stage: .planning)
        }
    }

    /// Adds the open variant to a project as its next variant and opens it there; the work it came from stays as it is.
    public func addCurrent(toProject id: String) {
        guard let carried = current, id != projectID else { return }
        choose(project: id)
        afterLoading { state in carried.copy(as: state.nextLetter) }
    }

    public func clone(_ id: String) {
        afterLoading { state in
            state.variants.first { $0.id == id }.map { $0.copy(as: state.nextLetter) }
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

    public func isHidden(part id: String) -> Bool {
        hiddenParts.contains(id)
    }

    public func toggle(part id: String) {
        if hiddenParts.contains(id) { hiddenParts.remove(id) } else { hiddenParts.insert(id) }
    }

    public func figure(_ cabinet: LibraryCabinet) -> [Face2D] {
        figure(String(width(of: cabinet)) + cabinet.code, library: [cabinet])
    }

    public func figure(token: String) -> [Face2D] {
        figure(token, library: library())
    }

    private func figure(_ token: String, library: [LibraryCabinet]) -> [Face2D] {
        let code = SegmentParser.parse(token).first?.code ?? ""
        let key = FigureKey(token: token, cabinet: library.first { $0.code == code })
        if let known = figures[key] { return known }
        let made = PlanEngine.figure(token, packs: packs, library: key.cabinet.map { [$0] } ?? [])
        figures[key] = made
        return made
    }

    public func restyle(_ next: DrawingStyle?, key: String? = nil) {
        let before = style
        guard next != before else { return }
        style = next
        remember(key.map { "style." + $0 }) { state in state.restyle(before) }
    }

    public func choose(layout id: String) {
        relayout(id)
    }

    private func relayout(_ next: String?) {
        let before = layout
        guard packs.layout(next)?.id != packs.layout(before)?.id else { return }
        layout = next
        remember(nil) { state in state.relayout(before) }
    }

    @discardableResult
    public func undo() -> Bool {
        guard let undoManager, undoManager.canUndo else { return false }
        undoManager.undo()
        return true
    }

    public func dismissFailure() {
        failure = nil
    }

    public func fail(_ failure: DrawsFailure) {
        self.failure = failure
    }

    private var nextLetter: String {
        VariantEngine.nextLetter(taken: taken.union(variants.map(\.letter)))
    }

    private func afterLoading(_ make: @escaping @MainActor (DrawsState) -> Variant?) {
        let pending = loading
        let project = projectID
        Task { [weak self] in
            await pending?.value
            guard let self, self.projectID == project, self.listed, let made = make(self) else { return }
            self.insert(made)
        }
    }

    private func insert(_ variant: Variant) {
        variants = VariantEngine.sorted(variants + [variant])
        currentID = variant.id
        lastEdit = nil
        selectedZone = 0
        selectedSegment = 0
        store(variant)
        picture()
    }

    func change(key: String? = nil, _ edit: (inout Variant) -> Void) {
        guard let index = variants.firstIndex(where: { $0.id == currentID }) else { return }
        var variant = variants[index]
        edit(&variant)
        guard variant != variants[index] else { return }
        let before = variants[index]
        let spot = (zone: selectedZone, segment: selectedSegment)
        put(variant)
        remember(key) { state in state.restore(before, zone: spot.zone, segment: spot.segment) }
    }

    func changeZone(key: String? = nil, _ edit: (inout Zone) -> Void) {
        let index = selectedZone
        change(key: key.map { $0 + "." + (zone?.id ?? "") }) { variant in
            guard variant.zones.indices.contains(index) else { return }
            edit(&variant.zones[index])
        }
    }

    private func put(_ variant: Variant) {
        guard let index = variants.firstIndex(where: { $0.id == variant.id }) else { return }
        let photo = variants[index].room.photo
        variants[index] = variant
        if selectedZone >= variant.zones.count { selectedZone = max(0, variant.zones.count - 1) }
        if selectedSegment >= zone.map(\.parsed.count) ?? 0 { selectedSegment = 0 }
        store(variant)
        if variant.room.photo != photo || variant.sketch.underlay?.path != underlaid { picture() }
    }

    private func restore(_ variant: Variant, zone: Int, segment: Int) {
        guard let now = variants.first(where: { $0.id == variant.id }) else { return }
        let spot = (zone: selectedZone, segment: selectedSegment)
        if currentID != variant.id {
            currentID = variant.id
            picture()
        }
        selectedZone = zone
        selectedSegment = segment
        put(variant)
        remember(nil) { state in state.restore(now, zone: spot.zone, segment: spot.segment) }
    }

    func remember(_ key: String?, _ back: @escaping @MainActor (DrawsState) -> Void) {
        guard let undoManager else { return }
        let replaying = undoManager.isUndoing || undoManager.isRedoing
        if let key, !replaying, key == lastEdit, undoManager.canUndo { return }
        lastEdit = replaying ? nil : key
        undoManager.registerUndo(withTarget: self) { state in
            MainActor.assumeIsolated { back(state) }
        }
    }

    /// Writes all variants of the work without a project to the app's own store.
    private func keepDraft() {
        if draftName.isEmpty { draftName = freshWorkName() }
        guard let draftFile, let data = try? JSONEncoder().encode(variants) else { return }
        let previous = writing[""]
        writing[""] = Task { [weak self] in
            await previous?.value
            let written = await Task.detached {
                do {
                    try FileManager.default.createDirectory(at: draftFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try data.write(to: draftFile, options: .atomic)
                    return true
                } catch {
                    return false
                }
            }.value
            if written { self?.works = self?.listWorks() ?? [] } else { self?.failure = .variantUnwritable }
        }
    }

    func picture() {
        let path = current?.room.photo ?? ""
        if path != pictured {
            pictured = path
            picturing?.cancel()
            photo = nil
            if !path.isEmpty {
                picturing = fetch(path) { [weak self] data in
                    guard let self, self.pictured == path else { return }
                    self.photo = data
                }
            }
        }
        let under = current?.sketch.underlay?.path ?? ""
        if under != underlaid {
            underlaid = under
            underlaying?.cancel()
            underlayData = nil
            if !under.isEmpty {
                underlaying = fetch(under) { [weak self] data in
                    guard let self, self.underlaid == under else { return }
                    self.underlayData = data
                }
            }
        }
    }

    func fetch(_ path: String, _ done: @escaping @MainActor (Data?) -> Void) -> Task<Void, Never> {
        let project = project
        let port = port()
        return Task {
            let data: Data?
            if path.hasPrefix("/") {
                data = await Task.detached { try? Data(contentsOf: URL(fileURLWithPath: path)) }.value
            } else if let project, let port {
                data = try? await port.read(path, in: project)
            } else {
                data = nil
            }
            guard !Task.isCancelled else { return }
            done(data)
        }
    }

    public func flush() async {
        for task in writing.values { await task.value }
    }

    private func store(_ variant: Variant) {
        guard projectID != nil else { return keepDraft() }
        guard let project, let port = port() else {
            failure = .folder(.noRoot)
            return
        }
        guard let data = try? JSONEncoder().encode(variant) else { return }
        let previous = writing[variant.letter]
        writing[variant.letter] = Task { [weak self] in
            await previous?.value
            do {
                try await port.write(data, to: VariantEngine.path(variant.letter), in: project)
            } catch {
                guard let self, self.projectID == project.id else { return }
                if let failure = error as? ProjectFailure, failure != .unwritable {
                    self.failure = .folder(failure)
                } else {
                    self.failure = .variantUnwritable
                }
            }
        }
    }
}

struct FigureKey: Hashable {
    let token: String
    let cabinet: LibraryCabinet?
}
