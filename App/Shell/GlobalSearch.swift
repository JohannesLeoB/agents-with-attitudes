import Assistant
import Foundation
import Observation
import Shell
import Stash

enum FindKind: String, CaseIterable {
    case area
    case project
    case customer
    case contact
    case item
    case media
    case mail
    case note
    case setting
}

enum FindFace {
    case letters(String)
    case glyph(Icon)
    case media(MediaFile)
}

struct FindHit: Identifiable {
    let id: String
    let kind: FindKind
    let face: FindFace
    let title: String
    let meta: String
    let line: String
    var mention: Mention?
    let go: @MainActor () -> Void
}

@MainActor
@Observable
final class GlobalSearch {
    private(set) var open = false
    var query = "" {
        didSet { if query != oldValue { look() } }
    }
    private(set) var hits: [FindHit] = []
    private(set) var hot: String?
    @ObservationIgnored var quick: @MainActor (String) -> [FindHit] = { _ in [] }
    @ObservationIgnored var slow: @MainActor (String) async -> [FindHit] = { _ in [] }
    @ObservationIgnored private var run: Task<Void, Never>?

    var typed: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func show(_ text: String = "") {
        open = true
        if text != query {
            query = text
        } else {
            look()
        }
    }

    func dismiss() {
        run?.cancel()
        open = false
        query = ""
        hits = []
        hot = nil
    }

    func move(down: Bool) {
        let ids = hits.map(\.id)
        guard !ids.isEmpty else { return }
        let at = hot.flatMap { ids.firstIndex(of: $0) }
        let next = at.map { min(max($0 + (down ? 1 : -1), 0), ids.count - 1) } ?? (down ? 0 : ids.count - 1)
        hot = ids[next]
    }

    func choose() {
        guard let hit = hits.first(where: { $0.id == hot }) ?? hits.first else { return }
        go(hit)
    }

    func go(_ hit: FindHit) {
        dismiss()
        hit.go()
    }

    static func fits(_ fields: [String], _ tokens: [String]) -> Bool {
        tokens.allSatisfy { token in fields.contains { $0.localizedStandardContains(token) } }
    }

    static func tokens(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    private func look() {
        run?.cancel()
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            hits = []
            hot = nil
            return
        }
        let first = quick(text)
        settle(first)
        run = Task { [weak self] in
            guard let self else { return }
            let later = await self.slow(text)
            guard !Task.isCancelled, text == self.query.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
            self.settle(first + later)
        }
    }

    private func settle(_ found: [FindHit]) {
        let order = FindKind.allCases
        hits = found.enumerated().sorted { left, right in
            let l = order.firstIndex(of: left.element.kind) ?? 0, r = order.firstIndex(of: right.element.kind) ?? 0
            return l == r ? left.offset < right.offset : l < r
        }.map(\.element)
        if !hits.contains(where: { $0.id == hot }) { hot = hits.first?.id }
    }
}
