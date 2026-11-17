import Foundation
import SwiftData

public enum ProjectStatus: String, CaseIterable, Identifiable {
    case open = "offen"
    case running = "laufend"
    case done = "abgeschlossen"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .open: "Offen"
        case .running: "Laufend"
        case .done: "Abgeschlossen"
        }
    }
}

public enum LineState: String, CaseIterable {
    case need = "bedarf"
    case reserved = "reserviert"
    case consumed = "verbraucht"

    public var title: String {
        switch self {
        case .need: "Bedarf"
        case .reserved: "Reserviert"
        case .consumed: "Verbraucht"
        }
    }
}

@Model
public final class Project {
    public var uid: UUID = UUID()
    public var name: String = ""
    public var number: String = ""
    public var note: String = ""
    public var statusRaw: String = ProjectStatus.open.rawValue
    public var created: Date = Date()
    public var reference: String = ""

    public init(name: String, number: String = "", note: String = "") {
        self.name = name
        self.number = number
        self.note = note
    }

    public var status: ProjectStatus {
        get { ProjectStatus(rawValue: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    public var title: String {
        let label = name.trimmingCharacters(in: .whitespaces).isEmpty ? "Ohne Namen" : name
        return number.isEmpty ? label : "\(number) · \(label)"
    }

    public func title(_ references: [ProjectReference]) -> String {
        references.first { $0.id == reference && !reference.isEmpty }?.label ?? title
    }
}

@Model
public final class ProjectLine {
    public var projectUID: UUID = UUID()
    public var position: Int = 0
    public var qty: Int = 1
    public var assemblyPosition: Int = 0
    public var stateRaw: String = LineState.need.rawValue
    public var consumedDate: Date?

    public init(projectUID: UUID, position: Int, qty: Int, assemblyPosition: Int = 0) {
        self.projectUID = projectUID
        self.position = position
        self.qty = qty
        self.assemblyPosition = assemblyPosition
    }

    public var state: LineState {
        get { LineState(rawValue: stateRaw) ?? .need }
        set { stateRaw = newValue.rawValue }
    }
}
