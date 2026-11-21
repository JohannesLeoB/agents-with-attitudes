import Chrome
import Core
import Design
import Draws
import SwiftUI

struct PlanCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag
    let surfaces: DrawsSurfaces

    private var desk: SurfaceDesk { surfaces.plan }

    var body: some View {
        canvas
    }

    @ViewBuilder
    private var canvas: some View {
        if let variant = draws.current, draws.setup.sheet.drawable {
            DrawingSurface(frame: Bindable(desk).surface, turns: false) { frame in
                let corner = frame.view(CGPoint.zero)
                PlanSheet(draws: draws, variant: lifted(variant), unit: frame.scale, date: Date(), printed: false, drag: drag)
                    .offset(x: corner.x, y: corner.y)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                desk.size = size
                guard !desk.fitted, size.width > 0 else { return }
                desk.fitted = true
                desk.fit(Self.box(draws))
            }
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(characters: CharacterSet(charactersIn: "+=-01")) { press in
                guard press.modifiers.contains(.command) else { return .ignored }
                switch press.characters {
                case "0": desk.fit(Self.box(draws))
                case "1": desk.actual(Self.box(draws), scale: PlanEngine.pointsPerMillimetre)
                case "-": desk.zoom(by: 1 / Tokens.Scale.drawingButton)
                default: desk.zoom(by: Tokens.Scale.drawingButton)
                }
                return .handled
            }
        } else {
            DotCanvas {
                GeometryReader { proxy in
                    empty("draws.plan.noSheet")
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
        }
    }

    /// The plan sheet on the desk in millimetres.
    static func box(_ draws: DrawsState) -> CGRect {
        CGRect(x: 0, y: 0, width: draws.setup.sheet.width, height: draws.setup.sheet.height)
    }

    private func lifted(_ variant: Variant) -> Variant {
        var shown = variant
        for index in shown.zones.indices {
            if let lifted = drag.shown(zone: index, in: draws) { shown.zones[index] = lifted.zone }
        }
        return shown
    }

    private func empty(_ key: String) -> some View {
        ContentPlaceholder(kind: .empty, text: appearance.text(key), glyph: { EmptyView() }, action: { EmptyView() })
    }
}
