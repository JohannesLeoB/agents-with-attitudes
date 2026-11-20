import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct DeskLane: View {
    let session: AppSession
    let lane: LaneKind
    let titleKey: String
    let size: CGSize
    @Environment(\.appearance) private var appearance
    @State private var scrolled = false

    private var desk: DeskState { session.desk }

    private var pane: (any Pane)? { session.panes[desk.currentID] }

    private var title: PaneTitle { pane?.title(lane) ?? .key(titleKey) }

    private var name: PaneTitle { pane?.name(lane) ?? .key(titleKey) }

    private var ownsHead: Bool { pane?.ownsHead(lane) ?? false }

    var body: some View {
        let measure = desk.measure
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.lane))
        let folded = Double(size.width) <= measure.foldedWidth
        let strip = Double(size.width) < measure.foldThreshold
        let inner = max(size.width, CGFloat(desk.minimum[lane.index]))
        let fade = appearance.ease(Tokens.Duration.hover)
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { if folded { desk.openStrip(lane) } }
                .simultaneousGesture(TapGesture(count: 2).onEnded { desk.restLane(lane, doubleClick: NSEvent.doubleClickInterval) })
                .pointerStyle(folded ? PointerStyle.link : nil)
            marks
                .frame(width: size.width, height: size.height, alignment: .top)
                .opacity(strip ? 1 : 0)
                .allowsHitTesting(strip)
                .accessibilityHidden(!strip)
                .animation(fade, value: strip)
            VStack(spacing: 0) {
                if !ownsHead { header }
                content
            }
            .readsScrollEdge($scrolled)
            .frame(width: inner, height: size.height, alignment: .topLeading)
            .environment(\.laneVisibleWidth, strip ? 0 : size.width)
            .opacity(strip ? 0 : 1)
            .allowsHitTesting(!strip)
            .accessibilityHidden(strip)
            .animation(fade, value: strip)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(appearance.color(\.lane))
        .clipShape(shape)
        .shadowLayers(shape, \.lane)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title.text(appearance))
    }

    @ViewBuilder
    private var marks: some View {
        if let marks = pane?.marks(lane, height: Double(size.height)) {
            marks
        } else {
            LaneRail(marks: [titleMark])
        }
    }

    private var titleMark: RailMark {
        let text = title.string(appearance)
        let initials = Initials.from(text)
        return RailMark(id: "lane.title", face: initials.isEmpty ? .icon(.expand) : .text(initials), help: Text(verbatim: text),
                        selected: true) { desk.openStrip(lane) }
    }

    @ViewBuilder
    private var content: some View {
        if let pane { pane.content(lane) } else { Color.clear.frame(maxHeight: .infinity) }
    }

    private var header: some View {
        LaneHead(scrolled: scrolled, lane: lane, fold: LaneFold(desk: desk, lane: lane, name: name.string(appearance))) {
            if let shown = Self.headTitle(pane, lane: lane, key: titleKey) { HeaderTitle(text: shown.text(appearance)) }
        }
    }

    static func titleKey(_ entry: AreaEntry?, lane: LaneKind) -> String {
        switch lane {
        case .leading: entry?.lanes.leadingKey ?? ""
        case .center: ""
        case .trailing: entry?.lanes.trailingKey ?? ""
        }
    }

    static func headTitle(_ pane: (any Pane)?, lane: LaneKind, key: String) -> PaneTitle? {
        guard !(pane?.hidesTitle(lane) ?? false) else { return nil }
        return pane?.title(lane) ?? .key(key)
    }
}
