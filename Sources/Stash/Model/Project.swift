import Foundation
import SwiftData

enum ProjectStatus: String, CaseIterable, Identifiable {
    case open = "offen"
    case running = "laufend"
    case done = "abgeschlossen"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .open: "Offen"
        case .running: "Laufend"
        case .done: "Abgeschlossen"
        }
    }
}

enum LineState: String, CaseIterable {
    case need = "bedarf"
    case reserved = "reserviert"
    case consumed = "verbraucht"

    var title: String {
        switch self {
        case .need: "Bedarf"
        case .reserved: "Reserviert"
        case .consumed: "Verbraucht"
        }
    }
}

@Model
final class Project {
    var uid: UUID = UUID()
    var name: String = ""
    var number: String = ""
    var note: String = ""
    var statusRaw: String = ProjectStatus.open.rawValue
    var created: Date = Date()

    init(name: String, number: String = "", note: String = "") {
        self.name = name
        self.number = number
        self.note = note
    }

    var status: ProjectStatus {
        get { ProjectStatus(rawValue: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    var title: String {
        let label = name.trimmingCharacters(in: .whitespaces).isEmpty ? "Ohne Namen" : name
        return number.isEmpty ? label : "\(number) · \(label)"
    }
}

@Model
final class ProjectLine {
    var projectUID: UUID = UUID()
    var position: Int = 0
    var qty: Int = 1
    var assemblyPosition: Int = 0
    var stateRaw: String = LineState.need.rawValue
    var consumedDate: Date?

    init(projectUID: UUID, position: Int, qty: Int, assemblyPosition: Int = 0) {
        self.projectUID = projectUID
        self.position = position
        self.qty = qty
        self.assemblyPosition = assemblyPosition
    }

    var state: LineState {
        get { LineState(rawValue: stateRaw) ?? .need }
        set { stateRaw = newValue.rawValue }
    }
}
