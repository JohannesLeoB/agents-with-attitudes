import AppKit
import Chrome
import Design
import Hub
import Mail
import Shell
import SwiftUI

extension PartsSheet {
    struct Scene {
        let area: String
        let view: String
        let lane: LaneKind
        let prepare: @MainActor (PartsWorld) -> Void
        let content: @MainActor (PartsWorld) -> AnyView?
    }

    struct Breadth {
        let name: String
        let points: (LaneKind, String) -> Double
    }

    struct Shot: Encodable {
        let area: String
        let view: String
        let state: String
        let width: String
        let points: Double
        let height: Double
        let images: Picture
        let millis: Double
    }

    struct Scroll: Encodable {
        let area: String
        let view: String
        let state: String
        let width: String
        let content: Double
        let steps: Int
        let median: Double
        let slowest: Double
        let rows: Int?
    }

    struct StateName: Encodable {
        let name: String
        let file: String
    }

    struct WorldManifest: Encodable {
        let build: String
        let language: String
        let scale: Double
        let states: [StateName]
        let widths: [String]
        let shots: [Shot]
        let scrolls: [Scroll]
    }

    static let mailArea = "Mail"
    static let settingsArea = "Einstellungen"
    static let widthNames = ["schmal", "standard", "breit"]

    var scenes: [Scene] {
        [
            mailScene("Ordner", .leading) { _ in },
            mailScene("Liste", .center) { _ in },
            mailScene("Karte", .trailing) { world in
                if let last = world.sample.mail.cards.last { world.inbox.bring(.message(last.message)) }
            },
            mailScene("Entwurf", .trailing) { world in
                if let draft = world.drafts.first { world.inbox.bring(.draft(draft)) } else { world.inbox.compose() }
            },
            settingsScene("Gruppen", .leading, .connections, nil),
            settingsScene("Verbindungen", .center, .connections, nil),
            settingsScene("Ich", .trailing, .me, SettingsSection.profile.rawValue),
            settingsScene("Firma", .trailing, .company, SettingsSection.companyData.rawValue),
            settingsScene("Bereiche", .trailing, .areas, nil),
            settingsScene("Mailkonten", .trailing, .connections, "service.mailaccounts"),
            settingsScene("Claude", .trailing, .connections, SettingsEntry.service(ClaudeCredential.provider).id),
            settingsScene("Postfaecher", .trailing, .mail, SettingsSection.allMailboxes.rawValue),
            settingsScene("Ordner", .trailing, .projects, SettingsSection.projectFolder.rawValue),
        ]
    }

    private func mailScene(_ name: String, _ lane: LaneKind, prepare: @escaping @MainActor (PartsWorld) -> Void) -> Scene {
        Scene(area: Self.mailArea, view: name, lane: lane, prepare: prepare) { world in
            AnyView(InboxLane(session: world.session, lane: lane)
                .environment(\.session, world.session)
                .environment(\.desk, world.session.desk))
        }
    }

    private func settingsScene(_ name: String, _ lane: LaneKind, _ group: SettingsGroup, _ card: String?) -> Scene {
        Scene(area: Self.settingsArea, view: name, lane: lane, prepare: { world in
            guard let context = world.settingsContext else { return }
            let first = context.entryIDs(of: group, context.readings).first
            context.state.select(group, showing: card ?? ([.connections, .areas].contains(group) ? first : group.sections.first?.rawValue))
        }) { world in
            world.settingsContext.map { context in
                AnyView(SettingsLane(context: context, lane: lane)
                    .environment(\.session, world.session)
                    .environment(\.desk, world.session.desk))
            }
        }
    }

    private func breadths(_ book: WorldSample.Book) -> [Breadth] {
        let rest = Tokens.Size.laneRestWidth
        let narrow: (LaneKind, String) -> Double = { lane, area in
            switch lane {
            case .leading: area == Self.mailArea ? Tokens.Size.mailLaneMinimumLeft : Tokens.Size.laneMinimumLeft
            case .center: Tokens.Size.middleMinimumWidth
            case .trailing: Tokens.Size.laneMinimumRight
            }
        }
        let wide: (LaneKind, String) -> Double = { lane, area in book.wide[area + "." + lane.rawValue] ?? book.wide[lane.rawValue] ?? rest }
        return [Breadth(name: Self.widthNames[0], points: narrow), Breadth(name: Self.widthNames[1]) { _, _ in rest },
                Breadth(name: Self.widthNames[2], points: wide)]
    }

    func writeWorld(into target: URL) async throws {
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        let book = try WorldSample.load()
        let states = [try WorldSample.demo()] + book.states
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(Self.worldFolder + "-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        var shots: [Shot] = []
        var scrolls: [Scroll] = []
        for sample in states {
            let world = try await PartsWorld.build(sample, in: scratch)
            defer { world.close() }
            for scene in scenes {
                scene.prepare(world)
                try await Task.sleep(for: .seconds(book.settle))
                guard let view = scene.content(world) else { continue }
                var done: [Double: (Picture, Double)] = [:]
                for breadth in breadths(book) {
                    let points = breadth.points(scene.lane, scene.area)
                    let stem = [scene.area, scene.view, sample.file, breadth.name].joined(separator: "-")
                    let light = stem + "-light.png"
                    let dark = stem + "-dark.png"
                    if let earlier = done[points] {
                        try copy(earlier.0, to: Picture(light: light, dark: dark), in: target)
                        shots.append(Shot(area: scene.area, view: scene.view, state: sample.file, width: breadth.name, points: points,
                                          height: book.height, images: Picture(light: light, dark: dark), millis: earlier.1))
                        continue
                    }
                    var millis = 0.0
                    for (dark, name) in [(false, light), (true, dark)] {
                        let start = Date.now
                        let stage = stage(view, width: points, height: book.height, ground: \.lane, dark: dark, padded: false)
                        millis = max(millis, Date.now.timeIntervalSince(start) * Double(Self.millisPerSecond))
                        try await Task.sleep(for: .seconds(book.settle))
                        try capture(stage, to: target.appendingPathComponent(name))
                        if !dark, scene.lane == .center, let scroll = await measureScroll(stage, book: book) {
                            scrolls.append(Scroll(area: scene.area, view: scene.view, state: sample.file, width: breadth.name, content: scroll.content,
                                                  steps: scroll.steps, median: scroll.median, slowest: scroll.slowest,
                                                  rows: scene.area == Self.mailArea ? world.inbox.rows.count : nil))
                        }
                        stage.window.contentView = nil
                    }
                    done[points] = (Picture(light: light, dark: dark), millis)
                    shots.append(Shot(area: scene.area, view: scene.view, state: sample.file, width: breadth.name, points: points,
                                      height: book.height, images: Picture(light: light, dark: dark), millis: millis))
                }
            }
        }
        let manifest = WorldManifest(build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "",
                                     language: Bundle.main.preferredLocalizations.first ?? "", scale: Self.scale,
                                     states: states.map { StateName(name: $0.name, file: $0.file) }, widths: Self.widthNames,
                                     shots: shots, scrolls: scrolls)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(manifest).write(to: target.appendingPathComponent(Self.worldManifest))
        print("bauteilbogen welt: " + String(states.count) + " states, " + String(shots.count) + " shots, " + target.path)
    }

    static let worldManifest = "worst.json"
    static let millisPerSecond = Duration.seconds(1) / Duration.milliseconds(1)

    private func copy(_ source: Picture, to picture: Picture, in folder: URL) throws {
        let files = FileManager.default
        for (from, to) in [(source.light, picture.light), (source.dark, picture.dark)] {
            let destination = folder.appendingPathComponent(to)
            try? files.removeItem(at: destination)
            try files.copyItem(at: folder.appendingPathComponent(from), to: destination)
        }
    }

    private func measureScroll(_ stage: Stage, book: WorldSample.Book) async -> (content: Double, steps: Int, median: Double, slowest: Double)? {
        guard let scroller = scrollViews(stage.host).max(by: { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }),
              let document = scroller.documentView else { return nil }
        let clip = scroller.contentView
        var times: [Double] = []
        for _ in 0..<book.scrollSteps {
            let start = Date.now
            let top = min(clip.bounds.origin.y + clip.bounds.height, max(0, document.frame.height - clip.bounds.height))
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: top))
            scroller.reflectScrolledClipView(clip)
            stage.host.layoutSubtreeIfNeeded()
            stage.host.displayIfNeeded()
            times.append(Date.now.timeIntervalSince(start) * Double(Self.millisPerSecond))
            await Task.yield()
        }
        let sorted = times.sorted()
        guard !sorted.isEmpty else { return nil }
        return (document.frame.height, sorted.count, sorted[sorted.count / 2], sorted.last ?? 0)
    }

    private func scrollViews(_ view: NSView) -> [NSScrollView] {
        ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrollViews)
    }
}
