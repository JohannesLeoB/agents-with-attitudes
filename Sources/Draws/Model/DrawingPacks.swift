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

public struct DrawingLayout: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var cells: [DrawingCell]

    public init(id: String, cells: [DrawingCell]) {
        self.id = id
        self.cells = cells
    }
}

public struct DrawingPacks: Sendable {
    public var ci: CIPack?
    public var template: TemplatePack?
    public var material: MaterialPack?
    public var kitchen: KitchenSetup?
    public var layouts: [DrawingLayout]
    public var perspective: Double
    public var widthChain: [String]
    public var heightChain: [String]
    public var defects: [String]
    public var values: [String: SetupValue]

    public init(ci: CIPack? = nil, template: TemplatePack? = nil, material: MaterialPack? = nil, kitchen: KitchenSetup? = nil,
                layouts: [DrawingLayout] = [], perspective: Double = 0, widthChain: [String] = [], heightChain: [String] = [], defects: [String] = [],
                values: [String: SetupValue] = [:]) {
        self.ci = ci
        self.template = template
        self.material = material
        self.kitchen = kitchen
        self.layouts = layouts
        self.perspective = perspective
        self.widthChain = widthChain
        self.heightChain = heightChain
        self.defects = defects
        self.values = values
    }

    public static let empty = DrawingPacks()

    public var drawable: Bool { ci != nil && template != nil && kitchen != nil && !layouts.isEmpty }

    public func layout(_ id: String?) -> DrawingLayout? {
        layouts.first { $0.id == id } ?? layouts.first
    }
}
