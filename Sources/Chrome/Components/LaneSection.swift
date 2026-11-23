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

        public init(folded: [String] = [], hidden: [String] = []) {
            self.folded = folded
            self.hidden = hidden
        }
    }

    /// The part of the app the sections belong to; the same section id folds separately in each scope.
    public var scope = ""
    public private(set) var folded: Set<String>
    public private(set) var hidden: Set<String>
    @ObservationIgnored public var changed: (Choice) -> Void = { _ in }

    public init(_ choice: Choice = Choice()) {
        folded = Set(choice.folded)
        hidden = Set(choice.hidden)
    }

    public var choice: Choice { Choice(folded: folded.sorted(), hidden: hidden.sorted()) }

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
}

/// A section head with what follows it; without lane sections in the environment it stays open like a plain block head.
/// The head folds the section, the lane head's menu hides it.
public struct LaneSection<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.laneSections) private var sections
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
                .contentShape(Rectangle())
                .onTapGesture(perform: toggle)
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
