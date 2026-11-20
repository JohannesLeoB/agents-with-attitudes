import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct Hairline: View {
    @Environment(\.appearance) private var appearance
    let tone: KeyPath<Colors, ColorValue>

    public init(tone: KeyPath<Colors, ColorValue> = \.line) {
        self.tone = tone
    }

    public var body: some View {
        Rectangle().fill(appearance.color(tone)).frame(height: CGFloat(Tokens.Size.hairline))
    }
}
