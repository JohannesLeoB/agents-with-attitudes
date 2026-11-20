import AppKit
import Assistant
import Chrome
import Core
import Design
import Foundation
import Hub
import Mail
import Observation
import Project
import Shell
import Stash
import SwiftUI

struct HintPreference: PreferenceKey {
    struct Hint: Equatable {
        let key: String
        let point: CGPoint
    }

    static let defaultValue: Hint? = nil

    static func reduce(value: inout Hint?, nextValue: () -> Hint?) {
        value = value ?? nextValue()
    }
}
