import Core
import CoreGraphics
import CryptoKit
import Design
import Foundation

public enum MessagePDF {
    public static func render(_ message: OpenMessage, page: CGSize, margin: CGFloat, locale: Locale) -> Data? {
        let date = message.summary.receivedAt.map { dated($0, locale: locale) }
        let head = [message.summary.subject, message.summary.from, date].compactMap { $0 }.filter { !$0.isEmpty }
        return render(text: (head + ["", body(message)]).joined(separator: "\n"), page: page, margin: margin)
    }

    private static func body(_ message: OpenMessage) -> String {
        message.plainText ?? message.summary.snippet
    }

    private static func dated(_ date: Date, locale: Locale) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .shortened, locale: locale))
    }

    public static func render(text: String, page: CGSize, margin: CGFloat) -> Data? {
        PagedPDF.render(text: text, size: Tokens.TextSize.body, page: page, margin: margin)
    }

    public static func html(template: String, message: OpenMessage, locale: Locale) -> String {
        let summary = message.summary
        let names = (message.attachments.isEmpty ? summary.attachments : message.attachments).map(\.filename)
        let values = [
            "subject": summary.subject, "from": summary.fromRaw.isEmpty ? summary.from : summary.fromRaw, "to": summary.toRaw,
            "cc": summary.ccRaw, "date": summary.receivedAt.map { dated($0, locale: locale) } ?? "",
            "body": body(message), "attachments": names.joined(separator: "\n")
        ]
        var filled = template
        for (name, value) in values {
            let escaped = HTMLEngine.escaped(value).replacingOccurrences(of: "\n", with: "<br>")
            for marker in ["{{{\(name)}}}", "{{\(name)}}", "{{ \(name) }}"] {
                filled = filled.replacingOccurrences(of: marker, with: escaped)
            }
        }
        return filled
    }

    public static func render(_ string: NSAttributedString, page: CGSize, margin: CGFloat) -> Data? {
        PagedPDF.render(string, page: page, margin: margin)
    }
}
