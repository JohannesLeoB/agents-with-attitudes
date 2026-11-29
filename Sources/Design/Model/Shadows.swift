public struct Shadows: Sendable, Equatable {
    public let lane: [ShadowLayer]
    public let knob: [ShadowLayer]
    public let floating: [ShadowLayer]
    public let stackDrop: [ShadowLayer]
    public let stackFlatDrop: [ShadowLayer]
    public let stackFlatFront: [ShadowLayer]
    public let dragImage: [ShadowLayer]
    public let overviewHover: [ShadowLayer]
    public let dialog: [ShadowLayer]
}

public extension Shadows {
    static let light = Shadows(lane: [ShadowLayer(inset: false, x: 0.0, y: 0.0, blur: 0.0, spread: 1.0, color: ColorValue(0.9098, 0.9098, 0.9098, 1.0))], knob: [ShadowLayer(inset: false, x: 0.0, y: 1.0, blur: 2.0, spread: 0.0, color: ColorValue(0.0, 0.0, 0.0, 0.2))], floating: [ShadowLayer(inset: false, x: 0.0, y: 0.0, blur: 0.0, spread: 1.0, color: ColorValue(0.0, 0.0, 0.0, 0.08)), ShadowLayer(inset: false, x: 0.0, y: 8.0, blur: 24.0, spread: 0.0, color: ColorValue(0.0, 0.0, 0.0, 0.1))], stackDrop: [ShadowLayer(inset: false, x: 0.0, y: -8.0, blur: 16.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.16))], stackFlatDrop: [ShadowLayer(inset: false, x: 0.0, y: -6.0, blur: 16.0, spread: -10.0, color: ColorValue(0.0, 0.0, 0.0, 0.18))], stackFlatFront: [ShadowLayer(inset: false, x: 0.0, y: -8.0, blur: 24.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.22))], dragImage: [ShadowLayer(inset: false, x: 0.0, y: 8.0, blur: 24.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.22))], overviewHover: [ShadowLayer(inset: false, x: 0.0, y: 14.0, blur: 28.0, spread: -18.0, color: ColorValue(0.0, 0.0, 0.0, 0.4))], dialog: [ShadowLayer(inset: false, x: 0.0, y: 0.0, blur: 0.0, spread: 4.0, color: ColorValue(0.898, 0.898, 0.898, 0.8)), ShadowLayer(inset: false, x: 0.0, y: 25.0, blur: 50.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.25))])
    static let dark = Shadows(lane: [ShadowLayer(inset: false, x: 0.0, y: 0.0, blur: 0.0, spread: 1.0, color: ColorValue(0.1647, 0.1647, 0.1647, 1.0))], knob: [ShadowLayer(inset: false, x: 0.0, y: 1.0, blur: 2.0, spread: 0.0, color: ColorValue(0.0, 0.0, 0.0, 0.2))], floating: [ShadowLayer(inset: false, x: 0.0, y: 0.0, blur: 0.0, spread: 1.0, color: ColorValue(1.0, 1.0, 1.0, 0.1)), ShadowLayer(inset: false, x: 0.0, y: 8.0, blur: 24.0, spread: 0.0, color: ColorValue(0.0, 0.0, 0.0, 0.5))], stackDrop: [ShadowLayer(inset: false, x: 0.0, y: -8.0, blur: 16.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.55))], stackFlatDrop: [ShadowLayer(inset: false, x: 0.0, y: -6.0, blur: 16.0, spread: -10.0, color: ColorValue(0.0, 0.0, 0.0, 0.18))], stackFlatFront: [ShadowLayer(inset: false, x: 0.0, y: -8.0, blur: 24.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.22))], dragImage: [ShadowLayer(inset: false, x: 0.0, y: 8.0, blur: 24.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.22))], overviewHover: [ShadowLayer(inset: false, x: 0.0, y: 14.0, blur: 28.0, spread: -18.0, color: ColorValue(0.0, 0.0, 0.0, 0.4))], dialog: [ShadowLayer(inset: false, x: 0.0, y: 0.0, blur: 0.0, spread: 4.0, color: ColorValue(0.149, 0.149, 0.149, 1.0)), ShadowLayer(inset: false, x: 0.0, y: 25.0, blur: 50.0, spread: -12.0, color: ColorValue(0.0, 0.0, 0.0, 0.25))])
}
