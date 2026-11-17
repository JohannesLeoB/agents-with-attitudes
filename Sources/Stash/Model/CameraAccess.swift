import Foundation

public enum CameraAccess: String, Sendable {
    case granted
    case undecided
    case denied
    case restricted

    public var key: String { "settings.datasets.camera." + rawValue }
}
