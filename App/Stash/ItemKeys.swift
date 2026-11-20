import AppKit
import Chrome
import QuickLook
import Stash
import SwiftData
import SwiftUI

struct ItemKeys: ViewModifier {
    let items: [Item]
    @Environment(StashState.self) private var app
    @Environment(\.appearance) private var appearance
    @Environment(\.modelContext) private var context
    @State private var preview: URL?

    func body(content: Content) -> some View {
        content
            .quickLookPreview($preview, in: items.compactMap { $0.pictureURL(app.images) })
            .onChange(of: preview) { _, url in follow(url) }
            .eventMonitor(.keyDown) { sample in key(sample) }
    }

    private func follow(_ url: URL?) {
        guard let url, let item = items.first(where: { $0.pictureURL(app.images) == url }), app.selectedPosition != item.position else { return }
        app.select(item.position)
    }

    private func step(_ delta: Int) {
        guard !items.isEmpty else { return }
        let at = items.firstIndex { $0.position == app.selectedPosition }
        let next = at.map { min(max($0 + delta, 0), items.count - 1) } ?? 0
        app.select(items[next].position)
        app.reveal(false)
    }

    private func key(_ sample: EventSample) -> Bool {
        let event = sample.event
        guard sample.local != nil, event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
              !(event.window?.firstResponder is NSText) else { return false }
        switch event.specialKey {
        case .upArrow?:
            step(-1)
            return true
        case .downArrow?:
            step(1)
            return true
        default:
            break
        }
        if let delta = StockSteps.key(event.charactersIgnoringModifiers ?? ""),
           let item = items.first(where: { $0.position == app.selectedPosition }) {
            StockNudge.run(item, by: delta, app: app, context: context, appearance: appearance)
            return true
        }
        guard event.charactersIgnoringModifiers == MediaActions.previewKey,
              let url = items.first(where: { $0.position == app.selectedPosition })?.pictureURL(app.images) else { return false }
        if event.isARepeat { return true }
        preview = preview == nil ? url : nil
        return true
    }
}

extension View {
    func itemKeys(_ items: [Item]) -> some View {
        modifier(ItemKeys(items: items))
    }
}
