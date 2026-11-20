import Foundation
import SwiftData

public enum ProjectStatus: String, CaseIterable, Identifiable, Sendable {
    case open
    case running
    case done

    static let stored: [String: ProjectStatus] = ["offen": .open, "laufend": .running, "abgeschlossen": .done]

    public init?(stored value: String) {
        guard let status = ProjectStatus(rawValue: value) ?? Self.stored[value] else { return nil }
        self = status
    }

    public var id: String { rawValue }

    public var key: String { "stash.project.status." + rawValue }
}

public enum LineState: String, CaseIterable, Sendable {
    case need
    case reserved
    case consumed

    static let stored: [String: LineState] = ["bedarf": .need, "reserviert": .reserved, "verbraucht": .consumed]

    public init?(stored value: String) {
        guard let state = LineState(rawValue: value) ?? Self.stored[value] else { return nil }
        self = state
    }

    public var key: String { "stash.project.line." + rawValue }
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
        get { ProjectStatus(stored: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    public func title(unnamed: String) -> String {
        let label = name.trimmingCharacters(in: .whitespaces).isEmpty ? unnamed : name
        return number.isEmpty ? label : "\(number) \u{00B7} \(label)"
    }

    public func title(_ references: [ProjectReference], unnamed: String) -> String {
        references.first { $0.id == reference && !reference.isEmpty }?.label ?? title(unnamed: unnamed)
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
        get { LineState(stored: stateRaw) ?? .need }
        set { stateRaw = newValue.rawValue }
    }
}
