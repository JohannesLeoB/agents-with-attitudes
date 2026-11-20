import Foundation

public struct SheetFonts: Sendable, Equatable {
    public var sans: String
    public var mono: String

    public init(sans: String, mono: String? = nil) {
        self.sans = sans
        self.mono = mono ?? sans
    }
}
