import Chrome
import Design
import SwiftUI

enum AssistantSurface {
    case panel
    case lane

    var ink: InkSet { self == .panel ? .inverse : .lane }

    var field: KeyPath<Colors, ColorValue> { self == .panel ? \.inverseField : \.well }

    var hot: KeyPath<Colors, ColorValue> { self == .panel ? \.inverseHot : \.hover }

    var button: TextButtonKind { self == .panel ? .inverse : .neutral }

    var primary: TextButtonKind { self == .panel ? .inverse : .accent }

    var primaryPlate: KeyPath<Colors, ColorValue>? { self == .panel ? \.inverseHot : nil }

    var sendTone: KeyPath<Colors, ColorValue> { self == .panel ? \.inverse : \.onInverse }

    var inset: CGFloat { self == .panel ? CGFloat(Tokens.Spacing.step4) : 0 }
}

extension EnvironmentValues {
    @Entry var assistantSurface = AssistantSurface.panel
}
