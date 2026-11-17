import Chrome
import Core
import Design
import Foundation
import Shell
import Stash

@MainActor
enum MediaText {
    static func glyph(_ kind: MediaKind) -> Icon {
        switch kind {
        case .image: .render
        case .pdf: .docText
        case .video: .eye
        case .document: .doc
        case .other: .attach
        }
    }

    static func date(_ date: Date?, appearance: Appearance) -> String {
        guard let date else { return "" }
        let locale = appearance.locale
        if Calendar.current.isDateInToday(date) { return date.formatted(.dateTime.hour().minute().locale(locale)) }
        return date.formatted(.dateTime.day().month(.abbreviated).year().locale(locale))
    }

    static func moment(_ date: Date?, appearance: Appearance) -> String {
        guard let date else { return "" }
        return date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute().locale(appearance.locale))
    }

    static func pixels(_ facts: MediaFacts?, appearance: Appearance) -> String {
        guard let width = facts?.width, let height = facts?.height else { return "" }
        return appearance.format("stash.media.pixels", Format.number(width), Format.number(height))
    }

    static func duration(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite else { return "" }
        return Duration.seconds(seconds.rounded()).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow))
    }

    static func location(_ facts: MediaFacts?) -> String {
        guard let latitude = facts?.latitude, let longitude = facts?.longitude else { return "" }
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(Tokens.Count.coordinateDigits))
        return latitude.formatted(style) + ", " + longitude.formatted(style)
    }

    static func meta(_ file: MediaFile, appearance: Appearance) -> String {
        var parts: [String] = []
        if file.cloud { parts.append(appearance.string("stash.media.cloud")) }
        let pixels = pixels(file.facts, appearance: appearance)
        if !pixels.isEmpty { parts.append(pixels) }
        if let pages = file.facts?.pages { parts.append(Format.number(pages) + " " + appearance.string("stash.media.fact.pages")) }
        let length = duration(file.facts?.duration)
        if !length.isEmpty { parts.append(length) }
        if let size = file.size { parts.append(Format.bytes(size)) }
        return parts.joined(separator: " \u{00B7} ")
    }
}
