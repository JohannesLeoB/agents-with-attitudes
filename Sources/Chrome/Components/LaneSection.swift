import Design
import Observation
import SwiftUI

/// Which sections of a lane the user folded or hid, per scope (an editor, a card); the lane head lists them to show or hide.
@MainActor
@Observable
public final class LaneSections {
    public struct Choice: Codable, Equatable, Sendable {
        public var folded: [String]
        public var hidden: [String]
        /// Block order per scope, as the user dragged it.
        public var orders: [String: [String]]?

        public init(folded: [String] = [], hidden: [String] = [], orders: [String: [String]]? = nil) {
            self.folded = folded
            self.hidden = hidden
            self.orders = orders
        }
    }

    /// The part of the app the sections belong to; the same section id folds separately in each scope.
    public var scope = ""
    public private(set) var folded: Set<String>
    public private(set) var hidden: Set<String>
    public private(set) var orders: [String: [String]]
    /// The blocks the lane offers right now, in the order its code lists them.
    @ObservationIgnored private var present: [String] = []
    @ObservationIgnored public var changed: (Choice) -> Void = { _ in }

    public init(_ choice: Choice = Choice()) {
        folded = Set(choice.folded)
        hidden = Set(choice.hidden)
        orders = choice.orders ?? [:]
    }

    public var choice: Choice { Choice(folded: folded.sorted(), hidden: hidden.sorted(), orders: orders.isEmpty ? nil : orders) }

    /// The blocks in the user's order; blocks the user never moved keep their place after the block that precedes them in code.
    public func ordered(_ ids: [String]) -> [String] {
        present = ids
        var result = (orders[scope] ?? []).filter(ids.contains)
        for (index, id) in ids.enumerated() where !result.contains(id) {
            let before = ids[..<index].last(where: result.contains)
            result.insert(id, at: before.flatMap { result.firstIndex(of: $0) }.map { $0 + 1 } ?? 0)
        }
        return result
    }

    /// Moves a block onto another one's place: below it when dragged downwards, above it when dragged upwards.
    public func move(_ id: String, onto target: String) {
        var order = ordered(present)
        guard id != target, let from = order.firstIndex(of: id), let to = order.firstIndex(of: target) else { return }
        order.remove(at: from)
        let place = order.firstIndex(of: target).map { from < to ? $0 + 1 : $0 } ?? order.endIndex
        order.insert(id, at: place)
        orders[scope] = order
        changed(choice)
    }

    public func isFolded(_ id: String) -> Bool { folded.contains(key(id)) }
    public func isHidden(_ id: String) -> Bool { hidden.contains(key(id)) }

    public func toggleFold(_ id: String) {
        folded.formSymmetricDifference([key(id)])
        changed(choice)
    }

    public func toggleHidden(_ id: String) {
        hidden.formSymmetricDifference([key(id)])
        changed(choice)
    }

    public func showAll(_ ids: [String]) {
        hidden.subtract(ids.map(key))
        changed(choice)
    }

    private func key(_ id: String) -> String { scope + "|" + id }
}

/// A section the lane head offers to show or hide.
public struct LaneSectionEntry: Equatable, Sendable {
    public let id: String
    public let title: String
}

public struct LaneSectionList: PreferenceKey {
    public static let defaultValue: [LaneSectionEntry] = []
    public static func reduce(value: inout [LaneSectionEntry], nextValue: () -> [LaneSectionEntry]) {
        value += nextValue().filter { entry in !value.contains { $0.id == entry.id } }
    }
}

extension EnvironmentValues {
    @Entry public var laneSections: LaneSections?
    /// The movable block a section belongs to; sections of one block move together.
    @Entry public var laneBlock: String?
}

/// What a dragged section head carries: the block it moves.
public struct LaneBlockDrag: Codable, Transferable, Sendable {
    static let marker = "alfa-lane-block"

    var kind = LaneBlockDrag.marker
    let id: String

    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}

/// A section head with what follows it; without lane sections in the environment it stays open like a plain block head.
/// The head folds the section, the lane head's menu hides it.
public struct LaneSection<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.laneSections) private var sections
    @Environment(\.laneBlock) private var block
    @State private var targeted = false
    let id: String
    let title: String
    let detail: Text?
    let help: Text?
    let content: Content

    public init(id: String, title: String, detail: Text? = nil, help: Text? = nil, @ViewBuilder content: () -> Content) {
        self.id = id
        self.title = title
        self.detail = detail
        self.help = help
        self.content = content()
    }

    public var body: some View {
        let entry = [LaneSectionEntry(id: id, title: title)]
        if let sections, sections.isHidden(id) {
            Color.clear.frame(height: 0).preference(key: LaneSectionList.self, value: entry)
        } else if let sections {
            let open = !sections.isFolded(id)
            let toggle = { withAnimation(appearance.ease(Tokens.Duration.expand)) { sections.toggleFold(id) } }
            VStack(alignment: .leading, spacing: 0) {
                SectionHead(text: Text(verbatim: title), detail: detail) {
                    HStack(spacing: Raster.gap) {
                        if let help { HelpMark(help) }
                        Disclosure(open: open, help: "", content: { EmptyView() }, action: toggle)
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .background(targeted ? appearance.color(\.selection) : .clear)
                .contentShape(Rectangle())
                .onTapGesture(perform: toggle)
                .modifier(BlockMove(sections: sections, block: block, title: title, targeted: $targeted))
                if open { content }
            }
            .preference(key: LaneSectionList.self, value: entry)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                BlockHead(text: Text(verbatim: title), detail: detail, help: help)
                content
            }
        }
    }
}

/// Lets a section head be dragged onto another head to move its block there.
private struct BlockMove: ViewModifier {
    @Environment(\.appearance) private var appearance
    let sections: LaneSections
    let block: String?
    let title: String
    @Binding var targeted: Bool

    func body(content: Content) -> some View {
        if let block {
            content
                .draggable(LaneBlockDrag(id: block)) {
                    Text(verbatim: title).designText(\.inkTertiary, Tokens.TextStyle.caption)
                }
                .dropDestination(for: LaneBlockDrag.self) { items, _ in
                    guard let moved = items.first(where: { $0.kind == LaneBlockDrag.marker }), moved.id != block else { return false }
                    withAnimation(appearance.ease(Tokens.Duration.expand)) { sections.move(moved.id, onto: block) }
                    return true
                } isTargeted: { targeted = $0 }
        } else {
            content
        }
    }
}
