import SwiftUI
import Observation

@MainActor
@Observable
public final class StashState {
    public var datasetName = Dataset.first.name
    public var datasetID = Dataset.first.id
    public let folder: URL
    @ObservationIgnored public var reveal: (Bool) -> Void = { _ in }
    @ObservationIgnored public var signal: (DatasetSignal) -> Void = { _ in }
    @ObservationIgnored public var diagnostics: (any DiagnosticsPort)?
    public var review = 0 {
        didSet { if review != oldValue { signal(datasetSignal) } }
    }
    public var failure: String? {
        didSet { if failure != oldValue { signal(datasetSignal) } }
    }
    public var workspace: Workspace = .items(.all)
    public var selectedPosition: Int?
    public var open: [Int] = []
    public var pinned: Set<Int> = []
    public var search = ""
    public var picked: [Int] = []
    public var openCategories: Set<String> = []
    public var pickedShown = false
    public var sortOption: SortOption = .position {
        didSet { persistLayout() }
    }
    public var groupBy: GroupBy = .category {
        didSet { persistLayout() }
    }
    public var viewMode: ViewMode = .table {
        didSet { persistLayout() }
    }
    public var basketTiles = false {
        didSet { persistLayout() }
    }
    public var isEditing = false
    public var detailTab: DetailTab = .master
    public var selectedCheckoutUID: UUID?
    public var link: DatasetLink?
    public var profile: SourceMapping?
    public var checks: [PackCheck] = []
    @ObservationIgnored public weak var shelf: DatasetShelf?
    public var toast: Phrase?
    public var toastSerial = 0
    public var toastUndo: (() -> Void)?
    public var toastFailed = false
    public let stage = DragStage()
    public let images: ImageStore
    public let attachments: ItemFileStore
    @ObservationIgnored private let defaults: UserDefaults

    public init(folder: URL, images: ImageStore, attachments: ItemFileStore, defaults: UserDefaults = .standard) {
        self.folder = folder
        self.images = images
        self.attachments = attachments
        self.defaults = defaults
        sortOption = StashSettings.choice(.sortOption, as: SortOption.self, fallback: .position, defaults: defaults)
        groupBy = StashSettings.choice(.groupBy, as: GroupBy.self, fallback: .category, defaults: defaults)
        viewMode = StashSettings.choice(.viewMode, as: ViewMode.self, fallback: .table, defaults: defaults)
        basketTiles = defaults.bool(forKey: StashSettings.Key.basketTiles.name)
    }

    public var datasetSignal: DatasetSignal { DatasetSignal(review: review, failure: failure) }

    public func persistLayout() {
        defaults.set(viewMode.rawValue, forKey: StashSettings.Key.viewMode.name)
        defaults.set(sortOption.rawValue, forKey: StashSettings.Key.sortOption.name)
        defaults.set(groupBy.rawValue, forKey: StashSettings.Key.groupBy.name)
        defaults.set(basketTiles, forKey: StashSettings.Key.basketTiles.name)
    }

    public func show(picked positions: [Int]) {
        picked = positions
        pickedShown = !positions.isEmpty
        search = ""
        workspace = .items(.all)
        select(positions.first)
    }

    public func pick(_ position: Int) {
        if let index = picked.firstIndex(of: position) { picked.remove(at: index) } else { picked.append(position) }
        if picked.isEmpty { pickedShown = false }
    }

    public func pickRange(to position: Int, in order: [Int]) {
        let anchor = (picked.last ?? selectedPosition).flatMap { order.firstIndex(of: $0) }
        guard let anchor, let end = order.firstIndex(of: position) else { return pick(position) }
        for next in order[min(anchor, end)...max(anchor, end)] where !picked.contains(next) { picked.append(next) }
    }

    public func clearPicked() {
        picked = []
        pickedShown = false
    }

    public func select(_ position: Int?) {
        if selectedPosition != position { isEditing = false }
        selectedPosition = position
        guard let position else { return }
        open.removeAll { $0 == position || !pinned.contains($0) }
        open.append(position)
    }

    public func bring(_ position: Int) {
        guard open.contains(position) else { return select(position) }
        if selectedPosition != position { isEditing = false }
        selectedPosition = position
        open.removeAll { $0 == position }
        open.append(position)
    }

    public func pin(_ position: Int) {
        pinned.insert(position)
    }

    public func close(_ position: Int) {
        open.removeAll { $0 == position }
        pinned.remove(position)
        if selectedPosition == position {
            isEditing = false
            selectedPosition = open.last
        }
    }

    public func notify(_ phrase: Phrase, undo: (() -> Void)? = nil, failed: Bool = false) {
        toast = phrase
        toastUndo = undo
        toastFailed = failed
        toastSerial += 1
    }

    public func dismissToast(_ serial: Int) {
        guard serial == toastSerial else { return }
        toast = nil
        toastUndo = nil
    }

    public func undoLast() -> Bool {
        guard let action = toastUndo else { return false }
        toastUndo = nil
        toast = nil
        action()
        return true
    }

    public func trace(_ id: String, code: String? = nil) {
        diagnostics?.record(.action, id, code: code)
    }

    public func fail(_ error: any Error, title: Phrase = Phrase("stash.alert.failed")) {
        diagnostics?.record(.error, "alert", code: DiagnosticsRelay.code(for: error))
        notify(.joined([title, Phrase(error)], separator: " \u{00B7} "), failed: true)
    }
}
