import Core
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

    var symbol: String {
        switch self {
        case .table: "tablecells"
        case .tiles: "square.grid.2x2"
        case .stacks: "square.stack"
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
    var gait: Gait = .playful
    @ObservationIgnored weak var shelf: StashShelf?
    var toast: String?
    var toastUndo: (() -> Void)?
    var alert: AlertMessage?
    let stage = DragStage()

    private var toastTask: Task<Void, Never>?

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
    }

    func notify(_ text: String, undo: (() -> Void)? = nil) {
        toast = text
        toastUndo = undo
        toastTask?.cancel()
        let seconds = undo == nil ? Tok.Motion.toast : Tok.Motion.toastUndo
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.toast = nil
            self?.toastUndo = nil
        }
    }

    func undoLast() {
        let action = toastUndo
        toastUndo = nil
        toast = nil
        toastTask?.cancel()
        action?()
    }

    func trace(_ id: String, code: String? = nil) {
        DiagnosticsRelay.shared.record(.action, id, code: code)
    }

    func fail(_ error: Error, title: String = "Das hat nicht geklappt") {
        DiagnosticsRelay.shared.record(.error, "alert", code: DiagnosticsRelay.code(for: error))
        alert = AlertMessage(title: title, text: Self.message(for: error))
    }

    static func message(for error: Error) -> String {
        if let failure = error as? SourceFailure { return message(for: failure) }
        let text = "\(error)"
        if text.contains("notConnected") { return "Die Quelle ist nicht verbunden. Zugang im Hub eintragen." }
        if text.contains("notAnArchive") { return "Die Datei ist kein lesbares ZIP-Archiv." }
        if text.contains("encrypted") || text.contains("zip64") || text.contains("unsupported(") { return "Dieses ZIP-Format wird nicht unterstützt (verschlüsselt, zip64 oder unbekannte Komprimierung)." }
        if text.contains("tooLarge") { return "Das Archiv ist zu groß oder enthält zu viele Dateien." }
        if text.contains("corrupt(") { return "Das Archiv ist beschädigt. Die Prüfsumme einer Datei stimmt nicht." }
        if text.contains("insecureURL") { return "Die Projektadresse muss mit https:// beginnen." }
        if text.contains("invalidTable") { return "Der Tabellenname der Quelle ist ungültig. Firmenwerte prüfen." }
        if text.contains("http(401)") || text.contains("http(403)") || text.contains("rejected(401") || text.contains("rejected(403") {
            return "Die Quelle hat den Zugang abgelehnt. Schlüssel im Hub prüfen."
        }
        if text.contains("http(404)") || text.contains("rejected(404") { return "Basis oder Tabelle der Quelle wurde nicht gefunden. Firmenwerte prüfen." }
        if text.contains("http(429)") { return "Die Quelle begrenzt gerade die Anfragen. Später erneut versuchen." }
        return error.localizedDescription
    }

    nonisolated static func message(for failure: SourceFailure) -> String {
        switch failure {
        case .notConnected: "Die Quelle ist nicht verbunden. Zugang im Hub eintragen."
        case .offline: "Keine Verbindung zur Quelle. Der Datensatz bleibt lokal benutzbar."
        case .rateLimited(let seconds): "Die Quelle bremst die Anfragen. Nächster Versuch in \(seconds) s."
        case .denied: "Die Quelle hat den Zugang abgelehnt. Schlüssel im Hub prüfen."
        case .notFound: "Basis oder Tabelle der Quelle wurde nicht gefunden."
        case .scopeMissing: "Dem Zugang fehlt das Recht, Basen und Tabellen aufzulisten. Basis von Hand eintragen."
        case .unreadable(let detail): "Die Antwort der Quelle war nicht lesbar: \(detail)"
        case .missingFiles(let count): "Anhänge nicht geladen: \(count). Später erneut versuchen; schon geladene bleiben liegen."
        }
    }
}
