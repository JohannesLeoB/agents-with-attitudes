import AppKit
import Chrome
import Design
import Draws
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// One page of a drawing, rendered once at a resolution that holds up when zoomed in.
struct OverlaySheet {
    let image: NSImage
    let size: CGSize
    let pages: Int

    static func load(_ url: URL, page: Int) -> OverlaySheet? {
        if let document = PDFDocument(url: url), document.pageCount > 0, let shown = document.page(at: min(max(page, 0), document.pageCount - 1)) {
            let bounds = shown.bounds(for: .mediaBox)
            let size = shown.rotation % 180 == 0 ? bounds.size : CGSize(width: bounds.height, height: bounds.width)
            let render = Tokens.Scale.overlayRender
            return OverlaySheet(image: shown.thumbnail(of: CGSize(width: size.width * render, height: size.height * render), for: .mediaBox),
                                size: size, pages: document.pageCount)
        }
        guard let image = NSImage(contentsOf: url) else { return nil }
        return OverlaySheet(image: image, size: image.size, pages: 1)
    }

    static let types: [UTType] = [.pdf, .image]

    /// Asks for two drawings and lays them on each other.
    @MainActor
    static func choose(_ draws: DrawsState, _ appearance: Appearance) {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = types
        panel.message = appearance.string("draws.overlay.choose")
        panel.directoryURL = draws.projectFolder ?? draws.templatesFolder()
        guard panel.runModal() == .OK, let pair = SheetOverlay.pair(panel.urls) else { return }
        draws.overlay = pair
    }
}

/// The light table: the older drawing in one ink, the newer in another; where both agree the lines print dark.
/// Dragging moves the newer drawing until the two lie on each other.
struct OverlayCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let overlay: SheetOverlay
    @Bindable var desk: SurfaceDesk
    @State private var older: OverlaySheet?
    @State private var newer: OverlaySheet?
    @State private var held: (x: Double, y: Double)?
    @FocusState private var focused: Bool

    private var box: CGRect {
        let below = CGRect(origin: .zero, size: older?.size ?? .zero)
        let above = CGRect(origin: CGPoint(x: overlay.shiftX, y: overlay.shiftY), size: newer?.size ?? .zero)
        return below.union(above)
    }

    var body: some View {
        DrawingSurface(frame: $desk.surface) { frame in
            if let older, let newer {
                let box = self.box
                let scale = frame.scale
                let corner = frame.view(box.origin)
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(SheetDrawing.paper.color(\.sheet))
                    if overlay.showsOlder {
                        inked(older, SheetDrawing.paper.colors.sheetOlder, scale: scale)
                            .offset(x: -box.minX * scale, y: -box.minY * scale)
                    }
                    if overlay.showsNewer {
                        inked(newer, SheetDrawing.paper.colors.sheetNewer, scale: scale)
                            .offset(x: (overlay.shiftX - box.minX) * scale, y: (overlay.shiftY - box.minY) * scale)
                            .blendMode(.multiply)
                    }
                }
                .frame(width: box.width * scale, height: box.height * scale, alignment: .topLeading)
                .compositingGroup()
                .shadowLayers(\.dragImage, shown: true)
                .rotationEffect(.radians(frame.angle), anchor: .topLeading)
                .offset(x: corner.x, y: corner.y)
                .allowsHitTesting(false)
            } else {
                ContentPlaceholder(kind: .empty, text: appearance.text("draws.overlay.unreadable"), glyph: { EmptyView() }, action: { EmptyView() })
                    .allowsHitTesting(false)
            }
            Color.clear
                .contentShape(Rectangle())
                .gesture(shifting(frame))
                .overlay {
                    RightClickOverlay(local: { screen, _ in
                        _ = MenuPanel.shared.show(entries: OverlayMenu.entries(draws, appearance), anchor: .point(screen), window: NSApp.keyWindow,
                                                  appearance: appearance)
                    })
                }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { desk.size = $0 }
        .onChange(of: box, initial: true) { _, box in desk.content = box }
        .task(id: [overlay.older.path, overlay.newer.path, String(overlay.olderPage), String(overlay.newerPage)]) {
            let fresh = older == nil || newer == nil
            older = OverlaySheet.load(overlay.older, page: overlay.olderPage)
            newer = OverlaySheet.load(overlay.newer, page: overlay.newerPage)
            if fresh || !desk.fitted {
                desk.fitted = true
                desk.fit(box)
            }
        }
        .onChange(of: [overlay.older.path, overlay.newer.path]) { _, _ in desk.fit(box) }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: CharacterSet(charactersIn: "+=-01")) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            switch press.characters {
            case "0": desk.fit(box)
            case "1": desk.actual(box)
            case "-": desk.zoom(by: 1 / Tokens.Scale.drawingButton)
            default: desk.zoom(by: Tokens.Scale.drawingButton)
            }
            return .handled
        }
        .onKeyPress(.leftArrow, phases: .down) { nudge($0, dx: -1, dy: 0) }
        .onKeyPress(.rightArrow, phases: .down) { nudge($0, dx: 1, dy: 0) }
        .onKeyPress(.upArrow, phases: .down) { nudge($0, dx: 0, dy: -1) }
        .onKeyPress(.downArrow, phases: .down) { nudge($0, dx: 0, dy: 1) }
        .onKeyPress(.escape) {
            draws.overlay = nil
            return .handled
        }
    }

    /// A black-on-white drawing printed in one ink: white stays paper, black takes the ink.
    private func inked(_ sheet: OverlaySheet, _ ink: ColorValue, scale: Double) -> some View {
        Image(nsImage: sheet.image)
            .resizable()
            .interpolation(.high)
            .colorInvert()
            .colorMultiply(Color(red: 1 - ink.red, green: 1 - ink.green, blue: 1 - ink.blue))
            .colorInvert()
            .frame(width: sheet.size.width * scale, height: sheet.size.height * scale)
    }

    private func shifting(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: Tokens.Size.dragStart)
            .onChanged { value in
                focused = true
                let start = held ?? (x: overlay.shiftX, y: overlay.shiftY)
                held = start
                let from = frame.world(value.startLocation)
                let to = frame.world(value.location)
                draws.overlay?.shiftX = start.x + to.x - from.x
                draws.overlay?.shiftY = start.y + to.y - from.y
            }
            .onEnded { _ in held = nil }
    }

    /// Arrow keys move the newer drawing by a point, with ⇧ by ten.
    private func nudge(_ press: KeyPress, dx: Double, dy: Double) -> KeyPress.Result {
        let step = press.modifiers.contains(.shift) ? 10.0 : 1.0
        draws.overlay?.shiftX += dx * step
        draws.overlay?.shiftY += dy * step
        return .handled
    }
}

/// Every command of the light table, the same in the right-click menu and the head.
@MainActor
enum OverlayMenu {
    static func entries(_ draws: DrawsState, _ appearance: Appearance) -> [MenuEntry] {
        guard let overlay = draws.overlay else { return [] }
        return [
            .row(MenuItem(id: "overlay.older", label: Text(verbatim: appearance.format("draws.overlay.show", overlay.older.lastPathComponent)),
                          checked: overlay.showsOlder) { draws.overlay?.showsOlder.toggle() }),
            .row(MenuItem(id: "overlay.newer", label: Text(verbatim: appearance.format("draws.overlay.show", overlay.newer.lastPathComponent)),
                          checked: overlay.showsNewer) { draws.overlay?.showsNewer.toggle() }),
            .separator(id: "overlay.shown"),
            .row(MenuItem(id: "overlay.swap", label: appearance.text("draws.overlay.swap")) { draws.overlay?.swap() }),
            .row(MenuItem(id: "overlay.align", label: appearance.text("draws.overlay.align")) {
                draws.overlay?.shiftX = 0
                draws.overlay?.shiftY = 0
            }),
            .row(MenuItem(id: "overlay.other", label: appearance.text("draws.overlay.other")) { OverlaySheet.choose(draws, appearance) }),
            .separator(id: "overlay.end"),
            .row(MenuItem(id: "overlay.close", label: appearance.text("draws.overlay.close"), meta: Text(verbatim: "⎋")) { draws.overlay = nil }),
        ]
    }
}

/// Right lane of the light table: which drawing prints in which ink, each to show or hide.
struct OverlayPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let overlay = draws.overlay {
            VStack(alignment: .leading, spacing: 0) {
                BlockHead(key: "draws.overlay.title")
                row(overlay.older, ink: SheetDrawing.paper.colors.sheetOlder, key: "draws.overlay.older",
                    shown: Binding(get: { draws.overlay?.showsOlder ?? false }, set: { draws.overlay?.showsOlder = $0 }))
                row(overlay.newer, ink: SheetDrawing.paper.colors.sheetNewer, key: "draws.overlay.newer",
                    shown: Binding(get: { draws.overlay?.showsNewer ?? false }, set: { draws.overlay?.showsNewer = $0 }))
                BlockNote(text: appearance.text("draws.overlay.hint"))
            }
        }
    }

    private func row(_ url: URL, ink: ColorValue, key: String, shown: Binding<Bool>) -> some View {
        let swatch = Text(verbatim: "●").foregroundStyle(Color(red: ink.red, green: ink.green, blue: ink.blue))
        return FieldRow(label: Text("\(swatch) \(url.lastPathComponent)"),
                 sub: appearance.text(key)) {
            ToggleSwitch(isOn: shown, labelKey: key)
        }
    }
}
