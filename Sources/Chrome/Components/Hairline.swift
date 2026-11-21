import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct Hairline: View {
    @Environment(\.appearance) private var appearance
    let tone: KeyPath<Colors, ColorValue>
    let upright: Bool

    public init(tone: KeyPath<Colors, ColorValue> = \.line, upright: Bool = false) {
        self.tone = tone
        self.upright = upright
    }

    public var body: some View {
        let line = CGFloat(Tokens.Size.hairline)
        Rectangle().fill(appearance.color(tone)).frame(width: upright ? line : nil, height: upright ? nil : line)
    }
}
