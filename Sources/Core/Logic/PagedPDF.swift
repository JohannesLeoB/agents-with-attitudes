import CoreGraphics
import CoreText
import Foundation

public enum PagedPDF {
    public static func render(page: CGSize, draw: (CGContext, Int) -> Bool) -> Data? {
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return nil }
        var box = CGRect(origin: .zero, size: page)
        guard let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        var index = 0
        var more = true
        while more {
            context.beginPDFPage(nil)
            more = draw(context, index)
            context.endPDFPage()
            index += 1
        }
        context.closePDF()
        return data as Data
    }

    public static func render(_ string: NSAttributedString, page: CGSize, margin: CGFloat) -> Data? {
        let setter = CTFramesetterCreateWithAttributedString(string)
        let path = CGPath(rect: CGRect(origin: .zero, size: page).insetBy(dx: margin, dy: margin), transform: nil)
        var start = 0
        return render(page: page) { context, _ in
            let frame = CTFramesetterCreateFrame(setter, CFRange(location: start, length: 0), path, nil)
            CTFrameDraw(frame, context)
            let shown = CTFrameGetVisibleStringRange(frame).length
            start += shown
            return shown > 0 && start < string.length
        }
    }

    public static func render(text: String, size: Double, page: CGSize, margin: CGFloat) -> Data? {
        let font = CTFontCreateUIFontForLanguage(.system, size, nil)
        let key = NSAttributedString.Key(rawValue: kCTFontAttributeName as String)
        return render(NSAttributedString(string: text, attributes: font.map { [key: $0] }), page: page, margin: margin)
    }
}
