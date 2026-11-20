import AppKit
import Design
import Shell
import SwiftUI

public struct PressScaleButtonStyle: ButtonStyle {
    let scale: Double

    public init(scale: Double) {
        self.scale = scale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? CGFloat(scale) : 1)
    }
}
