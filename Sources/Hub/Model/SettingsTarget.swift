import Core
import Design
import Foundation

public enum SettingsTarget: Equatable, Codable, Sendable {
    case connector(String)

    private enum CodingKeys: String, CodingKey {
        case connector = "inlet"
    }
}
