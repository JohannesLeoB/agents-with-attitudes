import Foundation

public struct DrawingCell: Codable, Equatable, Sendable {
    public var view: ViewKind
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(view: ViewKind, x: Double, y: Double, width: Double, height: Double) {
        self.view = view
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct DrawingPacks: Sendable {
    public var ci: CIPack?
    public var template: TemplatePack?
    public var material: MaterialPack?
    public var kitchen: KitchenPack?
    public var cells: [DrawingCell]
    public var widthChain: [String]
    public var heightChain: [String]
    public var defects: [String]

    public init(ci: CIPack? = nil, template: TemplatePack? = nil, material: MaterialPack? = nil, kitchen: KitchenPack? = nil,
                cells: [DrawingCell] = [], widthChain: [String] = [], heightChain: [String] = [], defects: [String] = []) {
        self.ci = ci
        self.template = template
        self.material = material
        self.kitchen = kitchen
        self.cells = cells
        self.widthChain = widthChain
        self.heightChain = heightChain
        self.defects = defects
    }

    public static let empty = DrawingPacks()

    public var drawable: Bool { ci != nil && template != nil && kitchen != nil && !cells.isEmpty }
}
