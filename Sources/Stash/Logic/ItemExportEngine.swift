import Core
import CoreGraphics
import CoreText
import Design
import Foundation

@MainActor
public enum ItemExportEngine {
    public static var page: CGSize { CGSize(width: Tokens.Size.exportPageWidth, height: Tokens.Size.exportPageHeight) }

    public static var margin: CGFloat { CGFloat(Tokens.Size.exportPageMargin) }

    public static func csv(_ items: [Item]) -> Data {
        let extra = Item.extraColumns(of: items)
        return CSV.serialize(header: Item.columns + extra, rows: items.map { item in item.exportValues + extra.map { item.extraFields[$0] ?? "" } })
    }

    public static func textPages(_ text: String) -> Data? {
        PagedPDF.render(text: text, size: Tokens.TextSize.body, page: page, margin: margin)
    }

    public static func sheet(_ rows: [SheetLine], title: String, columns: [String], footer: (Int, Int) -> String) -> Data? {
        let row = CGFloat(Tokens.Size.exportRowHeight)
        let body = page.height - 2 * margin - 2 * row
        let perPage = max(1, Int(body / row))
        let pages = max(1, (rows.count + perPage - 1) / perPage)
        let plain = CTFontCreateUIFontForLanguage(.system, Tokens.TextSize.small, nil)
        let strong = CTFontCreateUIFontForLanguage(.emphasizedSystem, Tokens.TextSize.small, nil)
        let large = CTFontCreateUIFontForLanguage(.emphasizedSystem, Tokens.TextSize.title, nil)
        guard let plain, let strong, let large else { return nil }
        return PagedPDF.render(page: page) { context, index in
            var top = page.height - margin
            line(title, font: large, in: band(top, row), right: false, context: context)
            top -= row
            draw(columns, font: strong, top: top, row: row, context: context)
            top -= row
            context.setLineWidth(CGFloat(Tokens.Size.hairline))
            context.move(to: CGPoint(x: margin, y: top))
            context.addLine(to: CGPoint(x: page.width - margin, y: top))
            context.strokePath()
            for entry in rows.dropFirst(index * perPage).prefix(perPage) {
                draw(entry, font: plain, top: top, row: row, context: context)
                top -= row
            }
            line(footer(index + 1, pages), font: plain, in: CGRect(x: margin, y: 0, width: page.width - 2 * margin, height: margin), right: true,
                 context: context)
            return index + 1 < pages
        }
    }

    public static func table(_ rows: [[String]], columns: [SheetColumn], heading: [String], footer: (Int, Int) -> String) -> Data? {
        let row = CGFloat(Tokens.Size.exportRowHeight)
        let plain = CTFontCreateUIFontForLanguage(.system, Tokens.TextSize.small, nil)
        let strong = CTFontCreateUIFontForLanguage(.emphasizedSystem, Tokens.TextSize.small, nil)
        let large = CTFontCreateUIFontForLanguage(.emphasizedSystem, Tokens.TextSize.title, nil)
        guard let plain, let strong, let large else { return nil }
        let fonts = [strong, large] + Array(repeating: plain, count: max(0, heading.count - 2))
        let lines = Array(zip(heading, fonts)).filter { !$0.0.isEmpty }
        let perPage = max(1, Int((page.height - 2 * margin - CGFloat(lines.count + 1) * row) / row))
        let pages = max(1, (rows.count + perPage - 1) / perPage)
        let widths = widths(rows, columns: columns, plain: plain, strong: strong)
        return PagedPDF.render(page: page) { context, index in
            var top = page.height - margin
            for (text, font) in lines {
                line(text, font: font, in: band(top, row), right: false, context: context)
                top -= row
            }
            cells(columns.map(\.title), columns: columns, widths: widths, font: strong, top: top, context: context)
            top -= row
            context.setLineWidth(CGFloat(Tokens.Size.hairline))
            context.move(to: CGPoint(x: margin, y: top))
            context.addLine(to: CGPoint(x: page.width - margin, y: top))
            context.strokePath()
            for entry in rows.dropFirst(index * perPage).prefix(perPage) {
                cells(entry, columns: columns, widths: widths, font: plain, top: top, context: context)
                top -= row
            }
            line(footer(index + 1, pages), font: plain, in: CGRect(x: margin, y: 0, width: page.width - 2 * margin, height: margin), right: true,
                 context: context)
            return index + 1 < pages
        }
    }

    private static func widths(_ rows: [[String]], columns: [SheetColumn], plain: CTFont, strong: CTFont) -> [CGFloat] {
        let gap = CGFloat(Tokens.Size.exportColumnGap)
        let room = page.width - 2 * margin - gap * CGFloat(max(0, columns.count - 1))
        var widths = columns.indices.map { index in
            rows.map { index < $0.count ? width($0[index], font: plain) : 0 }.reduce(width(columns[index].title, font: strong), max)
        }
        let flexible = columns.indices.filter { columns[$0].flexible }
        let rest = room - columns.indices.filter { !columns[$0].flexible }.map { widths[$0] }.reduce(0, +)
        if rest > 0 { flexible.forEach { widths[$0] = rest / CGFloat(flexible.count) } }
        let total = widths.reduce(0, +)
        return total > room ? widths.map { $0 * room / total } : widths
    }

    private static func cells(_ texts: [String], columns: [SheetColumn], widths: [CGFloat], font: CTFont, top: CGFloat, context: CGContext) {
        let row = CGFloat(Tokens.Size.exportRowHeight)
        var left = margin
        for (index, column) in columns.enumerated() {
            let text = index < texts.count ? texts[index] : ""
            line(text, font: font, in: CGRect(x: left, y: top - row, width: widths[index], height: row), right: column.right, context: context)
            left += widths[index] + CGFloat(Tokens.Size.exportColumnGap)
        }
    }

    private static func width(_ text: String, font: CTFont) -> CGFloat {
        let key = NSAttributedString.Key(rawValue: kCTFontAttributeName as String)
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [key: font])), nil, nil, nil))
    }

    private static func band(_ top: CGFloat, _ height: CGFloat) -> CGRect {
        CGRect(x: margin, y: top - height, width: page.width - 2 * margin, height: height)
    }

    private static func slots(top: CGFloat, row: CGFloat) -> (photo: CGRect, name: CGRect, maker: CGRect, stock: CGRect) {
        let gap = CGFloat(Tokens.Size.exportColumnGap)
        let photo = CGFloat(Tokens.Size.exportPhotoSide)
        let maker = CGFloat(Tokens.Size.exportMakerWidth)
        let stock = CGFloat(Tokens.Size.exportStockWidth)
        let whole = band(top, row)
        let stockRect = CGRect(x: whole.maxX - stock, y: whole.minY, width: stock, height: row)
        let makerRect = CGRect(x: stockRect.minX - gap - maker, y: whole.minY, width: maker, height: row)
        let photoRect = CGRect(x: whole.minX, y: whole.midY - photo / 2, width: photo, height: photo)
        let nameRect = CGRect(x: photoRect.maxX + gap, y: whole.minY, width: max(0, makerRect.minX - gap - photoRect.maxX - gap), height: row)
        return (photoRect, nameRect, makerRect, stockRect)
    }

    private static func draw(_ columns: [String], font: CTFont, top: CGFloat, row: CGFloat, context: CGContext) {
        let place = slots(top: top, row: row)
        let names = columns + Array(repeating: "", count: max(0, 3 - columns.count))
        line(names[0], font: font, in: place.name, right: false, context: context)
        line(names[1], font: font, in: place.maker, right: false, context: context)
        line(names[2], font: font, in: place.stock, right: true, context: context)
    }

    private static func draw(_ entry: SheetLine, font: CTFont, top: CGFloat, row: CGFloat, context: CGContext) {
        let place = slots(top: top, row: row)
        if let image = entry.picture(), image.width > 0, image.height > 0 {
            let scale = min(place.photo.width / CGFloat(image.width), place.photo.height / CGFloat(image.height))
            let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: place.photo.midX - size.width / 2, y: place.photo.midY - size.height / 2,
                                           width: size.width, height: size.height))
        }
        line(entry.name, font: font, in: place.name, right: false, context: context)
        line(entry.maker, font: font, in: place.maker, right: false, context: context)
        line(entry.stock, font: font, in: place.stock, right: true, context: context)
    }

    private static func line(_ text: String, font: CTFont, in rect: CGRect, right: Bool, context: CGContext) {
        guard !text.isEmpty, rect.width > 0 else { return }
        let key = NSAttributedString.Key(rawValue: kCTFontAttributeName as String)
        let full = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [key: font]))
        let ellipsis = CTLineCreateWithAttributedString(NSAttributedString(string: "\u{2026}", attributes: [key: font]))
        let fitted = CTLineCreateTruncatedLine(full, Double(rect.width), .end, ellipsis) ?? full
        let width = CGFloat(CTLineGetTypographicBounds(fitted, nil, nil, nil))
        let x = right ? rect.maxX - width : rect.minX
        let y = rect.midY - (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
        context.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(fitted, context)
    }
}
