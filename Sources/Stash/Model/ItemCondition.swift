import Foundation

public enum ItemCondition: String, CaseIterable, Sendable {
    case new = "neu"
    case used = "gebraucht"
    case broken = "defekt"
    case unknown = "unbekannt"
}
