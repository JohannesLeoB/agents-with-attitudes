import Foundation

public enum DrawingError: Error, Equatable, Sendable {
    case empty
    case duplicateID(String)
    case invalidPart(String)
    case tooLarge(String)
    case unsupportedView(String)
    case invalidCamera
    case overflow
    case packUnreadable(String)

    public var key: String {
        switch self {
        case .empty: "draws.drawing.empty"
        case .duplicateID: "draws.drawing.duplicateID"
        case .invalidPart: "draws.drawing.invalidPart"
        case .tooLarge: "draws.drawing.tooLarge"
        case .unsupportedView: "draws.drawing.unsupportedView"
        case .invalidCamera: "draws.drawing.invalidCamera"
        case .overflow: "draws.drawing.overflow"
        case .packUnreadable: "draws.drawing.packUnreadable"
        }
    }

    public var arguments: [String] {
        switch self {
        case .duplicateID(let id), .invalidPart(let id), .tooLarge(let id), .unsupportedView(let id), .packUnreadable(let id): [id]
        case .empty, .invalidCamera, .overflow: []
        }
    }
}
