import Core
import Shell
import SwiftUI
import Observation

public struct AlertMessage: Identifiable {
    public let id = UUID()
    public let title: String
    public let text: String

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }
}
