import Foundation

public enum ProjectRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case inbox
    case infos
    case offersOut
    case offersIn
    case questionnaire
    case presentation
    case cad
    case trades
    case defectPhotos

    public var id: String { rawValue }

    public var key: String { "projects.role." + rawValue }
}
