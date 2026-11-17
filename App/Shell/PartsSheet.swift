import AppKit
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
    static let scale = 2.0

    let folder: URL
    let sample: PartsSample
    let desk: DeskState

    var lane: Double { Tokens.Size.laneRestWidth }
    var pad: Double { Tokens.Spacing.step16 }

    static func runIfAsked() {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag) else { return }
        let path = arguments.indices.contains(index + 1) ? arguments[index + 1] : FileManager.default.currentDirectoryPath
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            let sheet = try PartsSheet(folder: URL(fileURLWithPath: path, isDirectory: true), sample: PartsSample.load(), desk: deskSample())
            try sheet.write()
            exit(0)
        } catch {
            FileHandle.standardError.write(Data((String(describing: error) + "\n").utf8))
            exit(1)
        }
    }

    private static func deskSample() throws -> DeskState {
        guard let url = Bundle.main.url(forResource: "apps", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        let measure = Measure()
        let window = BlobSize(width: measure.windowMin.width, height: measure.windowMin.height)
        let desk = DeskState(directory: try AppDirectory(data: Data(contentsOf: url)), measure: measure, window: window)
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
        let host = NSHostingView(rootView: AnyView(root))
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.appearance = host.appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        if let layer = host.layer { round(layer) }
        defer { window.contentView = nil }
        guard let picture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int((size.width * Self.scale).rounded()),
                                             pixelsHigh: Int((size.height * Self.scale).rounded()), bitsPerSample: Int(UInt8.bitWidth),
                                             samplesPerPixel: RGBA.allCases.count, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                             bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
        picture.size = size
        host.cacheDisplay(in: host.bounds, to: picture)
        guard let data = picture.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url)
        return size
    }

    private func round(_ layer: CALayer) {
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
