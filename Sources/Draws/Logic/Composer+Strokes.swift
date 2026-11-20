import CoreGraphics
import Foundation

extension Composer {
    mutating func put(_ text: String, at p: CGPoint, size: Double, mono: Bool = false, anchor: Anchor = .start,
                      color: String? = nil, rotation: Double = 0) {
        guard !text.isEmpty else { return }
        sheet.items.append(.raw(.text(Run(text, origin: p, size: size, color: color ?? r.ci.ink, anchor: anchor,
                                          rotation: rotation, role: mono ? .mono : .sans))))
    }

    mutating func rule(_ a: CGPoint, _ b: CGPoint, width: Double, color: String) {
        sheet.items.append(.raw(.line(a, b, Paint(stroke: color, width: width))))
    }
}
