import CoreGraphics
import Foundation

extension Composer {
    func caps(_ text: String) -> String {
        r.template.deck?.caps == true ? text.uppercased() : text
    }

    mutating func zone(_ name: String, _ rect: CGRect, _ item: DrawingItem) {
        let page = PageTemplate(size: CGSize(width: sheet.width, height: sheet.height), zones: [name: rect])
        let filled = fill(page, [name: [item]], fonts: sheet.faces)
        sheet.items += filled.page.items.map(SheetItem.raw)
        if !filled.overflow.isEmpty, !sheet.defects.contains("deck.\(name)") { sheet.defects.append("deck.\(name)") }
    }

    mutating func caption(_ cell: Cell) {
        guard let d = r.template.deck, let text = r.project["caption.\(cell.id)"], !text.isEmpty else { return }
        let rect = CGRect(x: cell.frame.minX, y: cell.frame.maxY + d.captionGap, width: cell.frame.width, height: d.captionLeading * 4)
        zone("caption.\(cell.id)", rect,
             .textBlock(Block(caps(text), frame: CGRect(origin: .zero, size: rect.size), size: r.ci.textCaption,
                              color: r.ci.ink, leading: d.captionLeading, role: .mono)))
    }
}
