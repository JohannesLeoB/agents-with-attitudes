import Chrome
import Core
import Draws
import SwiftUI

@MainActor
enum DrawsText {
    static func kind(_ segment: Segment, _ appearance: Appearance) -> String {
        guard segment.kind == .drawers else { return appearance.string(segment.kind.key) }
        return segment.count == 1 ? appearance.string("draws.kind.drawers.one") : appearance.format(segment.kind.key, String(segment.count))
    }

    static func meta(count: Int, total: Int, _ appearance: Appearance) -> String {
        count == 1 ? appearance.format("draws.edition.meta.one", Format.number(total))
            : appearance.format("draws.edition.meta", String(count), Format.number(total))
    }

    static func project(_ draws: DrawsState, _ appearance: Appearance) -> String {
        draws.project?.title ?? appearance.string("draws.project.none")
    }
}
