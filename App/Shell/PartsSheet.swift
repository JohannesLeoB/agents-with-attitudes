import AppKit
import PDFKit
import Chrome
import Design
import Shell
import SwiftUI

@MainActor
struct PartsSheet {
    struct Variant {
        let name: String
        let values: [String: String]
        let width: Double?
        let height: Double?
        let ground: KeyPath<Colors, ColorValue>
        let view: () -> AnyView
    }

    struct Themed<Content: View>: View {
        @Environment(\.appearance) private var appearance
        let content: (Appearance) -> Content

        var body: some View { content(appearance) }
    }

    struct Part {
        let name: String
        let group: String
        let variants: [Variant]
    }

    struct Picture: Encodable {
        let light: String
        let dark: String
    }

    struct Entry: Encodable {
        let state: String
        let values: [String: String]
        let width: Double
        let height: Double
        let ground: String
        let images: Picture
    }

    struct Listing: Encodable {
        let name: String
        let group: String
        let states: [Entry]
    }

    struct Manifest: Encodable {
        let build: String
        let scale: Double
        let pad: Double
        let raster: [String: Double]
        let rasterImages: Picture
        let parts: [Listing]
    }

    static let flag = "--bauteilbogen"
    static let worldFlag = "--bauteilbogen-welt"
    static let worldFolder = "worst"
    static let scale = 2.0

    let folder: URL
    let sample: PartsSample
    let desk: DeskState

    var lane: Double { Tokens.Size.laneRestWidth }
    var pad: Double { Tokens.Spacing.step16 }

    static func runIfAsked() {
        let arguments = CommandLine.arguments
        let worldOnly = arguments.firstIndex(of: worldFlag)
        guard let index = worldOnly ?? arguments.firstIndex(of: flag) else { return }
        let path = arguments.indices.contains(index + 1) ? arguments[index + 1] : FileManager.default.currentDirectoryPath
        NSApplication.shared.setActivationPolicy(.prohibited)
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        let run = Run()
        Task { @MainActor in
            do {
                let sample = try PartsSample.load()
                let sheet = try PartsSheet(folder: folder, sample: sample, desk: deskSample(sample.window))
                if worldOnly == nil { try sheet.write() }
                try await sheet.writeWorld(into: worldOnly == nil ? folder.appendingPathComponent(worldFolder, isDirectory: true) : folder)
                run.code = 0
            } catch {
                FileHandle.standardError.write(Data((String(describing: error) + "\n").utf8))
                run.code = 1
            }
        }
        while run.code == nil { _ = RunLoop.main.run(mode: .default, before: Date.now.addingTimeInterval(1)) }
        exit(run.code ?? 1)
    }

    @MainActor
    final class Run {
        var code: Int32?
    }

    private static func deskSample(_ size: PartsSample.Window) throws -> DeskState {
        guard let url = Bundle.main.url(forResource: "areas", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        let window = PlaneSize(width: size.width, height: size.height)
        let desk = DeskState(directory: try AreaDirectory(data: Data(contentsOf: url)), measure: Measure(), window: window)
        desk.resize(window)
        return desk
    }

    var parts: [Part] { laneParts + cardParts + controlParts + drawingParts }

    func write() throws {
        let images = folder.appendingPathComponent("parts", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        var listings: [Listing] = []
        for part in parts {
            var entries: [Entry] = []
            for variant in part.variants {
                let stem = part.name + "-" + variant.name
                let light = "parts/" + stem + "-light.png"
                let dark = "parts/" + stem + "-dark.png"
                let size = try render(variant.view(), width: variant.width, height: variant.height, ground: variant.ground, dark: false,
                                      to: folder.appendingPathComponent(light))
                _ = try render(variant.view(), width: variant.width, height: variant.height, ground: variant.ground, dark: true,
                               to: folder.appendingPathComponent(dark))
                entries.append(Entry(state: variant.name, values: variant.values, width: Double(size.width), height: Double(size.height),
                                     ground: groundName(variant.ground), images: Picture(light: light, dark: dark)))
            }
            listings.append(Listing(name: part.name, group: part.group, states: entries))
        }
        let rasterLight = "raster.png"
        let rasterDark = "raster-dark.png"
        _ = try render(rasterView(), width: nil, height: nil, ground: \.ground, dark: false, padded: false,
                       to: folder.appendingPathComponent(rasterLight))
        _ = try render(rasterView(), width: nil, height: nil, ground: \.ground, dark: true, padded: false,
                       to: folder.appendingPathComponent(rasterDark))
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let manifest = Manifest(build: build, scale: Self.scale, pad: pad, raster: rasterValues(), rasterImages: Picture(light: rasterLight, dark: rasterDark),
                                parts: listings)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(manifest).write(to: folder.appendingPathComponent("bauteilbogen.json"))
        let count = listings.reduce(0) { $0 + $1.states.count }
        print("bauteilbogen: " + String(listings.count) + " parts, " + String(count) + " states, " + folder.path)
    }

    private func groundName(_ ground: KeyPath<Colors, ColorValue>) -> String {
        switch ground {
        case \Colors.inverse: "inverse"
        case \Colors.sheet: "sheet"
        case \Colors.well: "well"
        case \Colors.ground: "ground"
        default: "lane"
        }
    }

    private func render(_ view: AnyView, width: Double?, height: Double?, ground: KeyPath<Colors, ColorValue>, dark: Bool,
                        padded: Bool = true, to url: URL) throws -> CGSize {
        let stage = stage(view, width: width, height: height, ground: ground, dark: dark, padded: padded)
        defer { stage.window.contentView = nil }
        try capture(stage, to: url)
        return stage.size
    }

    struct Stage {
        let window: NSWindow
        let host: NSView
        let size: CGSize
    }

    func stage(_ view: AnyView, width: Double?, height: Double?, ground: KeyPath<Colors, ColorValue>, dark: Bool,
               padded: Bool = true) -> Stage {
        let appearance = Appearance(dark: dark, still: true)
        let edge = CGFloat(padded ? pad : 0)
        let root = view
            .frame(width: width.map { CGFloat($0) }, height: height.map { CGFloat($0) })
            .fixedSize(horizontal: width == nil, vertical: height == nil)
            .padding(edge)
            .background(appearance.color(ground))
            .environment(\.appearance, appearance)
            .environment(\.colorScheme, dark ? .dark : .light)
            .environment(\.desk, desk)
        NSApplication.shared.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let host = NSHostingView(rootView: AnyView(root))
        host.appearance = NSApplication.shared.appearance
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.appearance = host.appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return Stage(window: window, host: host, size: size)
    }

    func capture(_ stage: Stage, to url: URL) throws {
        try Self.capture(stage.host, size: stage.size, scale: Self.scale, to: url)
    }

    static func capture(_ host: NSView, size: CGSize, scale: Double, to url: URL) throws {
        host.layoutSubtreeIfNeeded()
        if let layer = host.layer { round(layer) }
        guard let picture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int((size.width * scale).rounded()),
                                             pixelsHigh: Int((size.height * scale).rounded()), bitsPerSample: Int(UInt8.bitWidth),
                                             samplesPerPixel: RGBA.allCases.count, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                             bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
        picture.size = size
        host.cacheDisplay(in: host.bounds, to: picture)
        paintPages(host, into: picture)
        guard let data = picture.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url)
    }

    /// PDFKit draws its pages in layers a display cache leaves out, so the visible pages are drawn into the picture where they sit.
    private static func paintPages(_ host: NSView, into picture: NSBitmapImageRep) {
        let views = pdfViews(in: host)
        guard !views.isEmpty, let context = NSGraphicsContext(bitmapImageRep: picture) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let cg = context.cgContext
        func place(_ rect: NSRect, from view: NSView) -> NSRect {
            let inHost = view.convert(rect, to: host)
            guard host.isFlipped else { return inHost }
            return NSRect(x: inHost.minX, y: host.bounds.height - inHost.maxY, width: inHost.width, height: inHost.height)
        }
        for view in views {
            guard let document = view.document else { continue }
            let visible = place(view.visibleRect, from: view)
            cg.saveGState()
            cg.clip(to: visible)
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { continue }
                let box = page.bounds(for: view.displayBox)
                let frame = place(view.convert(box, from: page), from: view)
                guard frame.intersects(visible), box.width > 0 else { continue }
                cg.setFillColor(NSColor.white.cgColor)
                cg.fill(frame)
                cg.saveGState()
                cg.translateBy(x: frame.minX, y: frame.minY)
                cg.scaleBy(x: frame.width / box.width, y: frame.height / box.height)
                page.draw(with: view.displayBox, to: cg)
                cg.restoreGState()
            }
            cg.restoreGState()
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func pdfViews(in view: NSView) -> [PDFView] {
        (view as? PDFView).map { [$0] } ?? view.subviews.flatMap(pdfViews)
    }

    private static func round(_ layer: CALayer) {
        if layer.cornerRadius > 0, layer.cornerRadius * 2 >= min(layer.bounds.width, layer.bounds.height) {
            layer.cornerCurve = .circular
        }
        layer.sublayers?.forEach(round)
    }

    private enum RGBA: CaseIterable {
        case red, green, blue, alpha
    }

    func variant<V: View>(_ name: String, _ values: [String: String] = [:], width: Double? = nil, height: Double? = nil,
                          ground: KeyPath<Colors, ColorValue> = \.lane, @ViewBuilder _ view: @escaping () -> V) -> Variant {
        Variant(name: name, values: values, width: width, height: height, ground: ground) { AnyView(view()) }
    }

    func text(_ value: String) -> Text { Text(verbatim: value) }
}
