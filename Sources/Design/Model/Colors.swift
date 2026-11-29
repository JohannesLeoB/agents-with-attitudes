public struct Colors: Sendable, Equatable {
    public let ground: ColorValue
    public let line: ColorValue
    public let lineStrong: ColorValue
    public let ink: ColorValue
    public let inkSecondary: ColorValue
    public let inkTertiary: ColorValue
    public let mark: ColorValue
    public let well: ColorValue
    public let hover: ColorValue
    public let handle: ColorValue
    public let inverse: ColorValue
    public let onInverse: ColorValue
    public let menu: ColorValue
    public let signal: ColorValue
    public let sheet: ColorValue
    public let sheetInk: ColorValue
    public let sheetInkSecondary: ColorValue
    public let sheetInkTertiary: ColorValue
    public let sheetLine: ColorValue
    public let glaze: ColorValue
    public let sheetWell: ColorValue
    public let sheetLineStrong: ColorValue
    public let onInverseSecondary: ColorValue
    public let onInverseTertiary: ColorValue
    public let onInverseLine: ColorValue
    public let orb: ColorValue
    public let orbEye: ColorValue
    public let lane: ColorValue
    public let veil: ColorValue
}

public extension Colors {
    static let light = Colors(ground: ColorValue(1.0, 1.0, 1.0, 1.0), line: ColorValue(0.9098, 0.9098, 0.9098, 1.0), lineStrong: ColorValue(0.851, 0.851, 0.851, 1.0), ink: ColorValue(0.0902, 0.0902, 0.0902, 1.0), inkSecondary: ColorValue(0.302, 0.302, 0.302, 1.0), inkTertiary: ColorValue(0.4196, 0.4196, 0.4196, 1.0), mark: ColorValue(0.5412, 0.5412, 0.5412, 1.0), well: ColorValue(0.9608, 0.9608, 0.9608, 1.0), hover: ColorValue(0.0, 0.0, 0.0, 0.05), handle: ColorValue(0.6392, 0.6392, 0.6392, 1.0), inverse: ColorValue(0.0902, 0.0902, 0.0902, 1.0), onInverse: ColorValue(1.0, 1.0, 1.0, 1.0), menu: ColorValue(1.0, 1.0, 1.0, 1.0), signal: ColorValue(0.702, 0.2549, 0.1804, 1.0), sheet: ColorValue(1.0, 1.0, 1.0, 1.0), sheetInk: ColorValue(0.0902, 0.0902, 0.0902, 1.0), sheetInkSecondary: ColorValue(0.302, 0.302, 0.302, 1.0), sheetInkTertiary: ColorValue(0.4196, 0.4196, 0.4196, 1.0), sheetLine: ColorValue(0.9098, 0.9098, 0.9098, 1.0), glaze: ColorValue(1.0, 1.0, 1.0, 0.75), sheetWell: ColorValue(0.9608, 0.9608, 0.9608, 1.0), sheetLineStrong: ColorValue(0.851, 0.851, 0.851, 1.0), onInverseSecondary: ColorValue(1.0, 1.0, 1.0, 0.8), onInverseTertiary: ColorValue(1.0, 1.0, 1.0, 0.6), onInverseLine: ColorValue(1.0, 1.0, 1.0, 0.3), orb: ColorValue(0.051, 0.051, 0.051, 1.0), orbEye: ColorValue(0.9804, 0.9804, 0.9804, 1.0), lane: ColorValue(1.0, 1.0, 1.0, 1.0), veil: ColorValue(0.0, 0.0, 0.0, 0.5))
    static let dark = Colors(ground: ColorValue(0.051, 0.051, 0.051, 1.0), line: ColorValue(0.1647, 0.1647, 0.1647, 1.0), lineStrong: ColorValue(0.2275, 0.2275, 0.2275, 1.0), ink: ColorValue(0.9804, 0.9804, 0.9804, 1.0), inkSecondary: ColorValue(0.851, 0.851, 0.851, 1.0), inkTertiary: ColorValue(0.6392, 0.6392, 0.6392, 1.0), mark: ColorValue(0.5412, 0.5412, 0.5412, 1.0), well: ColorValue(0.1216, 0.1216, 0.1216, 1.0), hover: ColorValue(1.0, 1.0, 1.0, 0.08), handle: ColorValue(0.4196, 0.4196, 0.4196, 1.0), inverse: ColorValue(0.9608, 0.9608, 0.9608, 1.0), onInverse: ColorValue(0.051, 0.051, 0.051, 1.0), menu: ColorValue(0.1216, 0.1216, 0.1216, 1.0), signal: ColorValue(0.8784, 0.5412, 0.4549, 1.0), sheet: ColorValue(1.0, 1.0, 1.0, 1.0), sheetInk: ColorValue(0.0902, 0.0902, 0.0902, 1.0), sheetInkSecondary: ColorValue(0.302, 0.302, 0.302, 1.0), sheetInkTertiary: ColorValue(0.4196, 0.4196, 0.4196, 1.0), sheetLine: ColorValue(0.9098, 0.9098, 0.9098, 1.0), glaze: ColorValue(1.0, 1.0, 1.0, 0.07), sheetWell: ColorValue(0.9608, 0.9608, 0.9608, 1.0), sheetLineStrong: ColorValue(0.851, 0.851, 0.851, 1.0), onInverseSecondary: ColorValue(0.0, 0.0, 0.0, 0.72), onInverseTertiary: ColorValue(0.0, 0.0, 0.0, 0.55), onInverseLine: ColorValue(0.0, 0.0, 0.0, 0.22), orb: ColorValue(0.051, 0.051, 0.051, 1.0), orbEye: ColorValue(0.9804, 0.9804, 0.9804, 1.0), lane: ColorValue(0.0784, 0.0784, 0.0784, 1.0), veil: ColorValue(0.0, 0.0, 0.0, 0.5))
}
