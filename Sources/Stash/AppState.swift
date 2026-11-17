import Core
import Shell
import SwiftUI
import Observation

enum Workspace: Hashable {
    case items(SidebarFilter)
    case basket(UUID)
    case receipts
    case reorder
    case project(UUID)
}

enum ViewMode: String, CaseIterable, Identifiable {
    case table = "tabelle"
    case tiles = "kacheln"
    case stacks = "stapel"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .table: "Tabelle"
        case .tiles: "Kacheln"
        case .stacks: "Stapel"
        }
    }

    var glyph: Icon {
        switch self {
        case .table: .list
        case .tiles: .grid
        case .stacks: .fan
        }
    }
}

enum DetailTab: String, CaseIterable, Identifiable {
    case master, stock, media, parts, history
    var id: String { rawValue }

    var title: String {
        switch self {
        case .master: "Stamm"
        case .stock: "Bestand"
        case .media: "Medien"
        case .parts: "Teile"
        case .history: "Verlauf"
        }
    }
}

struct AlertMessage: Identifiable {
    let id = UUID()
    let title: String
    let text: String
}

@MainActor
@Observable
final class AppState {
    var datasetName = StashDataset.first.name
    var datasetID = StashDataset.first.id
    var folder: URL?
    var proposals = false
    @ObservationIgnored var reveal: (Bool) -> Void = { _ in }
    @ObservationIgnored var signal: (DatasetSignal) -> Void = { _ in }
    var review = 0 {
        didSet { if review != oldValue { signal(datasetSignal) } }
    }
    var failure: String? {
        didSet { if failure != oldValue { signal(datasetSignal) } }
    }
    var workspace: Workspace = .items(.all)
    var selectedPosition: Int?
    var open: [Int] = []
    var pinned: Set<Int> = []
    var search = ""
    var picked: [Int] = []
    var openCategories: Set<String> = []
    var pickedShown = false
    var sortOption: SortOption = StashSettings.choice(.sortOption, as: SortOption.self, fallback: .position) {
        didSet { persistLayout() }
    }
    var groupBy: GroupBy = StashSettings.choice(.groupBy, as: GroupBy.self, fallback: .category) {
        didSet { persistLayout() }
    }
    var viewMode: ViewMode = StashSettings.choice(.viewMode, as: ViewMode.self, fallback: .table) {
        didSet { persistLayout() }
    }
    var isEditing = false
    var detailTab: DetailTab = .master
    var selectedCheckoutUID: UUID?
    var recognizer: ItemRecognizer?
    var link: DatasetLink?
    var profile: SourceMapping?
    var checks: [PackCheck] = []
    @ObservationIgnored weak var shelf: StashShelf?
    var toast: String?
    var toastSerial = 0
    var toastUndo: (() -> Void)?
    var alert: AlertMessage?
    let stage = DragStage()

    var datasetSignal: DatasetSignal { DatasetSignal(review: review, failure: failure) }

    func persistLayout() {
        let defaults = UserDefaults.standard
        defaults.set(viewMode.rawValue, forKey: StashSettings.Key.viewMode.name)
        defaults.set(sortOption.rawValue, forKey: StashSettings.Key.sortOption.name)
        defaults.set(groupBy.rawValue, forKey: StashSettings.Key.groupBy.name)
    }

    func show(picked positions: [Int]) {
        picked = positions
        pickedShown = !positions.isEmpty
        search = ""
        workspace = .items(.all)
        select(positions.first)
    }

    func select(_ position: Int?) {
        if selectedPosition != position { isEditing = false }
        selectedPosition = position
        guard let position else { return }
        open.removeAll { $0 == position || !pinned.contains($0) }
        open.append(position)
    }

    func bring(_ position: Int) {
        guard open.contains(position) else { return select(position) }
        if selectedPosition != position { isEditing = false }
        selectedPosition = position
        open.removeAll { $0 == position }
        open.append(position)
    }

    func pin(_ position: Int) {
        pinned.insert(position)
    }

    func close(_ position: Int) {
        open.removeAll { $0 == position }
        pinned.remove(position)
        if selectedPosition == position {
            isEditing = false
            selectedPosition = open.last
        }
    }

    func notify(_ text: String, undo: (() -> Void)? = nil) {
        toast = text
        toastUndo = undo
        toastSerial += 1
    }

    func dismissToast(_ serial: Int) {
        guard serial == toastSerial else { return }
        toast = nil
        toastUndo = nil
    }

    func undoLast() -> Bool {
        guard let action = toastUndo else { return false }
        toastUndo = nil
        toast = nil
        action()
        return true
    }

    func trace(_ id: String, code: String? = nil) {
        DiagnosticsRelay.shared.record(.action, id, code: code)
    }

    func fail(_ error: Error, title: String = "Das hat nicht geklappt") {
        DiagnosticsRelay.shared.record(.error, "alert", code: DiagnosticsRelay.code(for: error))
        alert = AlertMessage(title: title, text: Self.message(for: error))
    }

    static func message(for error: Error) -> String {
        let text = "\(error)"
        if text.contains("notAnArchive") { return "Die Datei ist kein lesbares ZIP-Archiv." }
        if text.contains("encrypted") || text.contains("zip64") || text.contains("unsupported(") { return "Dieses ZIP-Format wird nicht unterstützt (verschlüsselt, zip64 oder unbekannte Komprimierung)." }
        if text.contains("tooLarge") { return "Das Archiv ist zu groß oder enthält zu viele Dateien." }
        if text.contains("corrupt(") { return "Das Archiv ist beschädigt. Die Prüfsumme einer Datei stimmt nicht." }
        return error.localizedDescription
    }
}
