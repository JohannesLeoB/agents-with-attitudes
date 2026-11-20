import Design
import Foundation

public enum MarkFace: Equatable, Sendable {
    case text(String)
    case icon(Icon)
    case path(IconPath)
    case logo(ConnectorLogo)
}
