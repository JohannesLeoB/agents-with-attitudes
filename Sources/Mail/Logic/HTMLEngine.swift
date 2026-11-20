import Design
import Foundation

public enum Navigation: Equatable, Sendable {
    case allow
    case open
    case compose
    case cancel
}

public struct MailtoTarget: Equatable, Sendable {
    public let to: String
    public let cc: String
    public let subject: String
    public let body: String
}

public enum HTMLEngine {
    public static let ruleListID = "alfa.mail.block-remote"
    public static let inlineScheme = "cid"
    public static let blockRemoteRules = """
    [{"trigger":{"url-filter":"^https?://.*"},"action":{"type":"block"}}]
    """
    public static let measureScript = """
    (function(){var b=document.body,d=document.documentElement;b.style.transform='';b.style.width='';\
    var w=d.clientWidth,s=Math.max(b.scrollWidth,d.scrollWidth);\
    if(s>w+1){b.style.transformOrigin='0 0';b.style.width=s+'px';b.style.transform='scale('+(w/s)+')'}\
    return Math.ceil(b.getBoundingClientRect().height)})()
    """
    private static let openSchemes: Set<String> = ["http", "https"]
    private static let mailScheme = "mailto"
    private static let maxEntityLength = 10
    private static let namedEntities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "zwnj": "", "zwj": "", "shy": "",
        "auml": "\u{E4}", "ouml": "\u{F6}", "uuml": "\u{FC}", "Auml": "\u{C4}", "Ouml": "\u{D6}", "Uuml": "\u{DC}",
        "szlig": "\u{DF}", "euro": "\u{20AC}", "ndash": "\u{2013}", "mdash": "\u{2014}", "hellip": "\u{2026}",
        "laquo": "\u{AB}", "raquo": "\u{BB}", "bdquo": "\u{201E}", "ldquo": "\u{201C}", "rdquo": "\u{201D}",
        "lsquo": "\u{2018}", "rsquo": "\u{2019}", "copy": "\u{A9}", "reg": "\u{AE}",
        "agrave": "\u{E0}", "aacute": "\u{E1}", "acirc": "\u{E2}", "egrave": "\u{E8}", "eacute": "\u{E9}",
        "ecirc": "\u{EA}", "iacute": "\u{ED}", "oacute": "\u{F3}", "ocirc": "\u{F4}", "uacute": "\u{FA}",
        "ccedil": "\u{E7}", "ntilde": "\u{F1}", "bull": "\u{2022}", "middot": "\u{B7}", "trade": "\u{2122}",
        "deg": "\u{B0}", "times": "\u{D7}", "sect": "\u{A7}", "para": "\u{B6}", "plusmn": "\u{B1}",
        "pound": "\u{A3}", "yen": "\u{A5}", "cent": "\u{A2}"
    ]

    private static var family: String {
        Tokens.Family.text.map { $0 == "system-ui" ? $0 : "'\($0)'" }.joined(separator: ",")
    }

    public static func plain(_ html: String) -> String {
        HTMLPlainWriter.render(HTMLTokenizer.tokens(html))
    }

    public static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var rest = Substring(text)
        while let amp = rest.firstIndex(of: "&") {
            result += rest[..<amp]
            let after = rest[rest.index(after: amp)...]
            if let semi = after.firstIndex(of: ";"), after.distance(from: after.startIndex, to: semi) <= maxEntityLength {
                let name = String(after[..<semi])
                if let value = entity(name) {
                    result += value
                    rest = after[after.index(after: semi)...]
                    continue
                }
            }
            result += "&"
            rest = after
        }
        return result + rest
    }

    static func entity(_ name: String) -> String? {
        if name.hasPrefix("#x") || name.hasPrefix("#X") {
            return UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
        }
        if name.hasPrefix("#") {
            return UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
        }
        return namedEntities[name]
    }

    public static func inlineSource(_ reference: String, in images: [String: String]) -> InlineSource? {
        var key = reference.trimmingCharacters(in: .whitespaces)
        if key.lowercased().hasPrefix("cid:") { key = String(key.dropFirst(4)) }
        key = key.trimmingCharacters(in: CharacterSet(charactersIn: "<> "))
        guard let value = images[key] ?? key.removingPercentEncoding.flatMap({ images[$0] }), !value.isEmpty else { return nil }
        guard value.hasPrefix("data:") else { return .attachment(value) }
        guard let comma = value.firstIndex(of: ","),
              let data = Data(base64Encoded: String(value[value.index(after: comma)...])) else { return nil }
        let head = value[value.index(value.startIndex, offsetBy: 5)..<comma]
        let mime = head.split(separator: ";").first.map(String.init) ?? ""
        return .embedded(data, mime: mime.hasPrefix("image/") ? mime : mimeType(of: data))
    }

    static func inlineReferences(_ html: String) -> Set<String> {
        let marker = inlineScheme + ":"
        let stops = CharacterSet(charactersIn: "\"')").union(.whitespacesAndNewlines)
        var found: Set<String> = []
        var rest = html[...]
        while let range = rest.range(of: marker, options: .caseInsensitive) {
            let tail = rest[range.upperBound...]
            let bracketed = tail.hasPrefix("<")
            var reference = ""
            for character in tail {
                if character.unicodeScalars.contains(where: stops.contains) { break }
                if character == ">", !bracketed { break }
                reference.append(character)
                if character == ">" { break }
            }
            let decoded = reference.removingPercentEncoding ?? reference
            found.insert(decoded.trimmingCharacters(in: CharacterSet(charactersIn: "<> ")).lowercased())
            rest = tail
        }
        return found
    }

    public static func mimeType(of data: Data) -> String {
        let bytes = [UInt8](data.prefix(2))
        guard bytes.count == 2 else { return "application/octet-stream" }
        switch (bytes[0], bytes[1]) {
        case (0x89, 0x50): return "image/png"
        case (0xFF, 0xD8): return "image/jpeg"
        case (0x47, 0x49): return "image/gif"
        case (0x52, 0x49): return "image/webp"
        default: return "application/octet-stream"
        }
    }

    public static func navigation(scheme: String?, linkActivated: Bool, mainFrame: Bool) -> Navigation {
        let name = scheme?.lowercased() ?? ""
        if linkActivated {
            if name == mailScheme { return .compose }
            return openSchemes.contains(name) ? .open : .cancel
        }
        if mainFrame { return name.isEmpty || name == "about" ? .allow : .cancel }
        return .allow
    }

    public static func mailto(_ reference: String) -> MailtoTarget? {
        guard reference.lowercased().hasPrefix(mailScheme + ":") else { return nil }
        let rest = reference.dropFirst(mailScheme.count + 1)
        let halves = rest.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var fields: [String: String] = [:]
        for pair in (halves.count > 1 ? halves[1] : "").split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard kv.count == 2 else { continue }
            fields[kv[0].lowercased()] = String(kv[1]).removingPercentEncoding ?? String(kv[1])
        }
        let first = halves.first.map(String.init) ?? ""
        let direct = first.removingPercentEncoding ?? first
        let to = [direct, fields["to"] ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        return MailtoTarget(to: to, cc: fields["cc"] ?? "", subject: fields["subject"] ?? "", body: fields["body"] ?? "")
    }

    static func css(_ color: ColorValue) -> String {
        let parts = [color.red, color.green, color.blue].map { String(Int(($0 * 255).rounded())) }
        return "rgba(\(parts.joined(separator: ",")),\(color.alpha))"
    }

    public static func blockingImages(_ html: String, label: String) -> String {
        guard let pattern = try? NSRegularExpression(pattern: #"<img\b[^>]*\bsrc\s*=\s*["']?https?:[^>]*>"#, options: [.caseInsensitive]) else {
            return html
        }
        let tile = "<span class=\"alfa-blocked\">" + escaped(label) + "</span>"
        return pattern.stringByReplacingMatches(in: html, range: NSRange(html.startIndex..., in: html),
                                                withTemplate: NSRegularExpression.escapedTemplate(for: tile))
    }

    static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    public static func document(_ body: String, theme: HTMLTheme, locale: Locale) -> String {
        let head = """
        <!doctype html><html lang="\(locale.identifier(.bcp47))"><head><meta charset="utf-8">
        <style>
        :root { color-scheme: light; }
        html, body { margin: 0; padding: 0; background: \(css(theme.background)); overflow: hidden; }
        html, body { height: auto !important; min-height: 0 !important; }
        body { font: \(theme.fontSize)px/\(theme.lineHeight) \(family); color: \(css(theme.text));
               overflow-wrap: break-word; hyphens: auto; -webkit-hyphens: auto; display: flow-root; -webkit-text-size-adjust: 100%; }
        img { max-width: 100%; height: auto; }
        table { max-width: 100%; }
        a { color: \(css(theme.text)); text-decoration: underline; }
        blockquote { margin: 0; padding-left: \(theme.quoteGap)px; border-left: \(theme.quoteBar)px solid \(css(theme.line));
                     color: \(css(theme.secondary)); }
        pre { white-space: pre-wrap; }
        .alfa-blocked { display: inline-grid; place-items: center; box-sizing: border-box; vertical-align: top;
                        width: calc(50% - \(theme.tileGap / 2)px); aspect-ratio: \(theme.tileRatio);
                        margin: 0 \(theme.tileGap)px \(theme.tileGap)px 0; border-radius: \(theme.tileRadius)px;
                        background: repeating-linear-gradient(135deg, \(css(theme.tileWell)) 0 \(theme.tileStripe)px,
                                    \(css(theme.background)) \(theme.tileStripe)px \(theme.tileStripe * 2)px);
                        font-size: \(theme.tileTextSize)px; color: \(css(theme.tileInk)); }
        </style></head><body>
        """
        return head + body + "</body></html>"
    }
}

public struct HTMLTheme: Equatable, Sendable {
    let text: ColorValue
    let secondary: ColorValue
    let line: ColorValue
    let background: ColorValue
    let fontSize: Double
    let lineHeight: Double
    let quoteBar: Double
    let quoteGap: Double
    let tileWell: ColorValue
    let tileInk: ColorValue
    let tileTextSize: Double
    let tileStripe: Double
    let tileRatio: Double
    let tileRadius: Double
    let tileGap: Double

    public init(text: ColorValue, secondary: ColorValue, line: ColorValue, background: ColorValue, fontSize: Double,
                lineHeight: Double, quoteBar: Double, quoteGap: Double, tileWell: ColorValue, tileInk: ColorValue,
                tileTextSize: Double, tileStripe: Double, tileRatio: Double, tileRadius: Double, tileGap: Double) {
        self.tileWell = tileWell
        self.tileInk = tileInk
        self.tileTextSize = tileTextSize
        self.tileStripe = tileStripe
        self.tileRatio = tileRatio
        self.tileRadius = tileRadius
        self.tileGap = tileGap
        self.text = text
        self.secondary = secondary
        self.line = line
        self.background = background
        self.fontSize = fontSize
        self.lineHeight = lineHeight
        self.quoteBar = quoteBar
        self.quoteGap = quoteGap
    }
}

public enum InlineSource: Equatable, Sendable {
    case embedded(Data, mime: String)
    case attachment(String)
}

extension HTMLEngine {
    private static let remoteAttributes: Set<String> = ["src", "srcset", "background", "poster", "data"]
    private static let droppedTags: Set<String> = ["script", "link", "iframe", "frame", "embed", "object", "base"]
    private static let droppedEnds: Set<String> = ["script", "iframe", "frame", "embed", "object"]
    private static let cssURL = #"url\(\s*['"]?\s*(?:https?:)?//[^)]*\)"#
    private static let cssImport = #"@import[^;]*;?"#

    static func hasRemote(_ tokens: [HTMLToken]) -> Bool {
        tokens.contains { token in
            switch token.kind {
            case .text, .end: false
            case .raw: cssRemote(token.raw)
            case .start: startsRemote(token)
            }
        }
    }

    static func blocked(_ tokens: [HTMLToken]) -> String {
        var out = ""
        var owner = ""
        for token in tokens {
            switch token.kind {
            case .text:
                out += token.raw
            case .raw:
                if owner != "script" { out += owner == "style" ? clean(css: token.raw) : token.raw }
            case .start:
                owner = token.name
                out += neutral(token)
            case .end:
                if !droppedEnds.contains(token.name) { out += token.raw }
            }
        }
        return out
    }

    static func isRemote(_ value: String) -> Bool {
        let lower = value.lowercased()
        return lower.contains("http://") || lower.contains("https://") || lower.trimmingCharacters(in: .whitespaces).hasPrefix("//")
    }

    private static func startsRemote(_ token: HTMLToken) -> Bool {
        if token.name == "link", isRemote(token.attributes["href"] ?? "") { return true }
        if token.attributes.contains(where: { remoteAttributes.contains($0.key) && isRemote($0.value) }) { return true }
        return token.attributes["style"].map(cssRemote) ?? false
    }

    private static func cssRemote(_ css: String) -> Bool {
        css.range(of: cssURL, options: [.regularExpression, .caseInsensitive]) != nil
            || css.range(of: cssImport, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func clean(css: String) -> String {
        css.replacingOccurrences(of: cssImport, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: cssURL, with: "url()", options: [.regularExpression, .caseInsensitive])
    }

    private static func neutral(_ token: HTMLToken) -> String {
        if droppedTags.contains(token.name) { return "" }
        if token.name == "meta", token.attributes["http-equiv"]?.lowercased() == "refresh" { return "" }
        var attributes: [String: String] = [:]
        var changed = false
        for (key, value) in token.attributes {
            if remoteAttributes.contains(key), isRemote(value) {
                changed = true
            } else if key == "style", cssRemote(value) {
                attributes[key] = clean(css: value)
                changed = true
            } else {
                attributes[key] = value
            }
        }
        guard changed else { return token.raw }
        let pairs = attributes.sorted { $0.key < $1.key }.map { " \($0.key)=\"\($0.value.replacingOccurrences(of: "\"", with: "&quot;"))\"" }
        return "<" + token.name + pairs.joined() + (token.selfClosing ? " />" : ">")
    }
}

extension HTMLEngine {
    private enum Trigger {
        case container
        case tail
        case conditional
    }

    private static let containerClasses = ["gmail_quote", "yahoo_quoted", "protonmail_quote"]
    private static let tailIDs: Set<String> = ["divrplyfwdmsg", "appendonsend", "olk_src_body_section"]
    private static let forwardMarks = ["forwarded message", "weitergeleitete nachricht"]
    private static let attributionWindow = 40
    private static let attributionLength = 300

    static func parts(_ html: String) -> HTMLParts {
        let tokens = HTMLTokenizer.tokens(html)
        guard let fold = fold(tokens) else {
            return HTMLParts(body: html, blockedBody: blocked(tokens), quote: nil, remote: hasRemote(tokens))
        }
        let body = Array(tokens[..<fold.cut])
        let lines = fold.text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
        return HTMLParts(body: body.map(\.raw).joined(), blockedBody: blocked(body), quote: Quote(text: fold.text, lines: lines),
                         remote: hasRemote(tokens))
    }

    private static func fold(_ tokens: [HTMLToken]) -> (cut: Int, text: String)? {
        for (index, token) in tokens.enumerated() where token.kind == .start {
            guard let trigger = trigger(token) else { continue }
            let end = trigger == .tail ? tokens.count : endIndex(tokens, at: index)
            let inner = HTMLPlainWriter.render(Array(tokens[index..<end]))
            if trigger == .container, isForward(inner) { continue }
            var cut = index
            var head = ""
            if !Quoting.isAttribution(inner.components(separatedBy: "\n").first ?? ""),
               let found = attribution(tokens, before: index) {
                cut = found.start
                head = found.text + "\n"
            } else if trigger == .conditional {
                continue
            }
            if hasContent(Array(tokens[end...])) { return nil }
            guard !(head + inner).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            return (rule(tokens, before: cut), (head + inner).trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    private static func trigger(_ token: HTMLToken) -> Trigger? {
        let classes = token.attributes["class"]?.lowercased() ?? ""
        if tailIDs.contains(token.attributes["id"]?.lowercased() ?? "") { return .tail }
        if containerClasses.contains(where: classes.contains) { return .container }
        guard token.name == "blockquote" else { return nil }
        return token.attributes["type"]?.lowercased() == "cite" ? .container : .conditional
    }

    private static func isForward(_ text: String) -> Bool {
        let head = text.prefix(80).lowercased()
        return head.hasPrefix("---") && forwardMarks.contains(where: head.contains)
    }

    private static func endIndex(_ tokens: [HTMLToken], at start: Int) -> Int {
        let name = tokens[start].name
        guard !tokens[start].isVoid else { return start + 1 }
        var depth = 0
        for index in start..<tokens.count where tokens[index].name == name {
            if tokens[index].kind == .start, !tokens[index].isVoid { depth += 1 }
            if tokens[index].kind == .end { depth -= 1 }
            if depth == 0 { return index + 1 }
        }
        return tokens.count
    }

    private static func attribution(_ tokens: [HTMLToken], before cut: Int) -> (start: Int, text: String)? {
        var index = cut - 1
        let floor = max(0, cut - attributionWindow)
        while index >= floor {
            let text = Quoting.flat(HTMLPlainWriter.render(Array(tokens[index..<cut])))
            if text.count > attributionLength { return nil }
            if Quoting.isAttribution(text) { return (index, text) }
            index -= 1
        }
        return nil
    }

    private static func rule(_ tokens: [HTMLToken], before cut: Int) -> Int {
        var index = cut - 1
        while index >= 0, tokens[index].kind == .text, tokens[index].raw.allSatisfy(\.isWhitespace) { index -= 1 }
        guard index >= 0, tokens[index].kind == .start, tokens[index].name == "hr" else { return cut }
        return index
    }

    private static func hasContent(_ tokens: [HTMLToken]) -> Bool {
        tokens.contains { $0.kind == .start && $0.name == "img" } || !HTMLPlainWriter.render(tokens).isEmpty
    }
}

public enum LinkEngine {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    private static let schemes: Set<String> = ["http", "https", "mailto"]

    public static func attributed(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        guard let detector else { return result }
        for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let url = match.url, schemes.contains(url.scheme?.lowercased() ?? ""),
                  let found = Range(match.range, in: text), let range = Range(found, in: result) else { continue }
            result[range].link = url
        }
        return result
    }
}
