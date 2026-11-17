import Core
import Shell
import SwiftUI
import Observation

public enum DetailTab: String, CaseIterable, Identifiable {
    case master, stock, media, parts, history
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .master: "Stamm"
        case .stock: "Bestand"
        case .media: "Medien"
        case .parts: "Teile"
        case .history: "Verlauf"
        }
    }
}
