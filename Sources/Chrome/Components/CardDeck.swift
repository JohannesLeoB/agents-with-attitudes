import Design
import SwiftUI

public struct CardDeck<Head: View, Glyph: View>: View {
    @Environment(\.appearance) private var appearance
    let entries: [DeckEntry]
    let busy: Bool
    let help: (Bool, [DeckEntry]) -> String
    let menu: ((DeckEntry) -> [MenuEntry])?
    let pick: (DeckEntry) -> Void
    let closesOnPick: Bool
    let head: (Bool) -> Head
    let glyph: (Bool) -> Glyph
    @State private var shut = false
    @State private var flying: (entry: DeckEntry, level: Int)?
    @State private var lifted = false
    @State private var arrived = true
    @State private var flight: Task<Void, Never>?

    public init(entries: [DeckEntry], busy: Bool = false, help: @escaping (Bool, [DeckEntry]) -> String,
                menu: ((DeckEntry) -> [MenuEntry])? = nil, closesOnPick: Bool = false, pick: @escaping (DeckEntry) -> Void,
                @ViewBuilder head: @escaping (Bool) -> Head, @ViewBuilder glyph: @escaping (Bool) -> Glyph) {
        self.entries = entries
        self.busy = busy
        self.help = help
        self.menu = menu
        self.pick = pick
        self.closesOnPick = closesOnPick
        self.head = head
        self.glyph = glyph
    }

    private var open: Bool { !entries.isEmpty && !shut }

    private var waiting: [DeckEntry] { entries.filter(\.alert) }

    public var body: some View {
        let count = entries.count
        let shown = min(count, Tokens.Count.deckScrollAfter)
        let scrolls = open && count > shown
        ZStack(alignment: .top) {
            ScrollView(.vertical) {
                ZStack(alignment: .top) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { level, entry in
                        DeckLeaf(entry: entry, level: level, last: level == count - 1, named: arrived,
                                 menu: menu.map { build in { build(entry) } }) {
                            choose(entry, level: level)
                        }
                        .frame(height: Deck.height(open ? level + 1 : 0))
                        .animation(cardMotion(level, count: count), value: open)
                        .zIndex(Double(count - level))
                    }
                }
                .frame(height: Deck.height(open ? count : 0), alignment: .top)
            }
            .scrollDisabled(!scrolls)
            .scrollIndicators(scrolls ? .automatic : .hidden)
            .scrollClipDisabled(!scrolls)
            .frame(height: Deck.height(open ? shown : 0), alignment: .top)
            head(arrived)
                .background(appearance.color(\.lane))
                .lacquer(Deck.bottomRounded(open ? Tokens.Radius.card : 0), step: nil, drop: true, shown: open)
                .overlay(alignment: .topTrailing) {
                    if !entries.isEmpty {
                        DeckToggle(open: open, alert: !open && !waiting.isEmpty, help: help(open, waiting)) {
                            glyph(open)
                        } action: {
                            shut.toggle()
                        }
                        .padding(CGFloat(Tokens.Spacing.step8))
                    }
                }
                .zIndex(Double(count + 1))
            if let flying {
                DeckFlight(entry: flying.entry, level: flying.level, lifted: lifted)
                    .zIndex(Double(count + 2))
            }
        }
        .frame(height: Deck.height(open ? shown : 0), alignment: .top)
        .frame(maxWidth: .infinity)
        .animation(appearance.ease(open ? Tokens.Transition.deckOpen : Tokens.Transition.deckClose), value: open)
        .onDisappear(perform: land)
    }

    private func choose(_ entry: DeckEntry, level: Int) {
        guard !busy, flying == nil else { return }
        pick(entry)
        if closesOnPick { shut = true }
        guard !appearance.still else { return }
        flight?.cancel()
        lifted = false
        arrived = false
        flying = (entry, level)
        flight = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Tokens.Duration.flightStart))
            guard !Task.isCancelled else { return }
            lifted = true
            withAnimation(appearance.ease(Tokens.Duration.switchContentFade, Tokens.Easing.glassOut, delay: Tokens.Duration.switchFade)) { arrived = true }
            try? await Task.sleep(for: .seconds(Tokens.Duration.flightLife))
            guard !Task.isCancelled else { return }
            flying = nil
            lifted = false
        }
    }

    private func land() {
        flight?.cancel()
        flight = nil
        flying = nil
        lifted = false
        arrived = true
    }

    private func cardMotion(_ level: Int, count: Int) -> Animation? {
        let timing = open ? Tokens.Transition.deckOpen : Tokens.Transition.deckClose
        let stagger = open ? Double(level) * Tokens.Duration.deckOpenStagger : Double(count - 1 - level) * Tokens.Duration.deckCloseStagger
        return appearance.ease(timing.duration, timing.easing, delay: timing.delay + stagger)
    }
}
