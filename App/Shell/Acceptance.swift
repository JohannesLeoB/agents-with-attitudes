import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

@MainActor
final class Acceptance {
    static let flag = "--acceptance"
    static let outFlag = "--acceptance-out"
    static let report = "results.json"
    nonisolated static let yes = "true"
    nonisolated static let no = "false"
    static let darkTheme = "dark"
    static let tour = "everyArea"

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    let scenario: AcceptanceScenario
    let source: URL
    let out: URL
    let replay: ReplayClient
    let texts = Texts()
    private(set) var seen: [String] = []
    private(set) var narrowest: [LaneKind: Double] = [:]
    private(set) var shots = 0
    private(set) var stage: (window: NSWindow, host: NSView)?
    private var world: PartsWorld?

    init(scenario: AcceptanceScenario, source: URL, out: URL) {
        self.scenario = scenario
        self.source = source
        self.out = out
        replay = ReplayClient(scenario.replay ?? [])
    }

    var session: AppSession {
        guard let world else { preconditionFailure(Self.flag) }
        return world.session
    }

    var desk: DeskState { session.desk }

    var chat: ChatState { session.chat }

    static func runIfAsked() {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag) else { return }
        NSApplication.shared.setActivationPolicy(.prohibited)
        URLProtocol.registerClass(OfflineNetwork.self)
        let run = PartsSheet.Run()
        Task { @MainActor in
            run.code = await play(arguments, at: index) ? 0 : 1
        }
        while run.code == nil { _ = RunLoop.main.run(mode: .default, before: Date.now.addingTimeInterval(1)) }
        exit(run.code ?? 1)
    }

    private static func play(_ arguments: [String], at index: Int) async -> Bool {
        guard arguments.indices.contains(index + 1), let outIndex = arguments.firstIndex(of: outFlag),
              arguments.indices.contains(outIndex + 1) else {
            complain("usage: " + flag + " <scenario.json> " + outFlag + " <folder>")
            return false
        }
        let source = URL(fileURLWithPath: arguments[index + 1])
        let out = URL(fileURLWithPath: arguments[outIndex + 1], isDirectory: true)
        guard let home = borrowedHome() else {
            complain(flag + " needs a throwaway home: set HOME and CFFIXED_USER_HOME to an empty folder")
            return false
        }
        do {
            let acceptance = Acceptance(scenario: try AcceptanceScenario.load(source), source: source, out: out)
            return try await acceptance.play(in: home)
        } catch {
            complain(String(describing: error))
            return false
        }
    }

    private static func borrowedHome() -> URL? {
        guard let entry = getpwuid(getuid()), let owner = entry.pointee.pw_dir else { return nil }
        let real = URL(fileURLWithPath: String(cString: owner)).resolvingSymlinksInPath()
        let home = URL(fileURLWithPath: NSHomeDirectory()).resolvingSymlinksInPath()
        let files = FileManager.default
        let places = [files.homeDirectoryForCurrentUser, AppFolders.system]
        guard home.path != real.path, places.allSatisfy({ $0.resolvingSymlinksInPath().path.hasPrefix(home.path) }) else { return nil }
        return home
    }

    static func complain(_ text: String) {
        FileHandle.standardError.write(Data((text + "\n").utf8))
    }

    func play(in home: URL) async throws -> Bool {
        let files = FileManager.default
        try files.createDirectory(at: out, withIntermediateDirectories: true)
        let scratch = home.appendingPathComponent("acceptance-" + UUID().uuidString, isDirectory: true)
        defer { try? files.removeItem(at: scratch) }
        let world = try await PartsWorld.build(try scenario.sample(beside: source), in: scratch, provider: replay, http: OfflineNetwork.session(),
                                               attention: QuietAttention(), stash: true)
        self.world = world
        defer {
            stage?.window.contentView = nil
            world.close()
        }
        guard EarthFolderStore.folder().resolvingSymlinksInPath().path == world.folder.resolvingSymlinksInPath().path else {
            throw Failure(description: "alfa_earth " + EarthFolderStore.folder().path)
        }
        try plant(in: world.folder)
        build()
        watch()
        try await rest()
        var steps: [AcceptanceStep] = []
        for step in scenario.steps {
            if step.action == Self.tour {
                steps += await tour(step)
            } else {
                steps.append(await play(step))
            }
        }
        let left = await replay.left
        let report = AcceptanceReport(
            title: scenario.title, about: scenario.about ?? "",
            build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "",
            language: Bundle.main.preferredLocalizations.first ?? "",
            window: Format.number(Int(scenario.window.width)) + " x " + Format.number(Int(scenario.window.height)),
            pass: steps.allSatisfy(\.pass) && left == 0, network: OfflineNetwork.requests,
            replay: ["served": await replay.served, "left": left], steps: steps)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(report).write(to: out.appendingPathComponent(Self.report))
        return report.pass
    }

    private func plant(in folder: URL) throws {
        for (path, text) in scenario.files ?? [:] {
            let target = folder.appendingPathComponent(path)
            guard target.standardizedFileURL.path.hasPrefix(folder.standardizedFileURL.path) else { throw Failure(description: path) }
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: target)
        }
    }

    private func build() {
        let size = CGSize(width: scenario.window.width, height: scenario.window.height)
        let host = NSHostingView(rootView: WindowContent(session: session).frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        let window = AsideWindow(contentRect: CGRect(origin: AsideWindow.spot(size), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.contentView = host
        stage = (window, host)
        paint(dark: scenario.themes.first == Self.darkTheme)
        host.layoutSubtreeIfNeeded()
    }

    private func paint(dark: Bool) {
        let look = NSAppearance(named: dark ? .darkAqua : .aqua)
        NSApplication.shared.appearance = look
        stage?.window.appearance = look
        stage?.host.appearance = look
    }

    func stateLine() -> String {
        ConversationLane.stateLine(chat.phase, files: session.conversationFiles.count, texts: texts)
    }

    private func watch() {
        let (line, widths) = withObservationTracking { (stateLine(), desk.widths) } onChange: { [weak self] in
            Task { @MainActor in self?.watch() }
        }
        if seen.last != line { seen.append(line) }
        for lane in LaneKind.allCases {
            narrowest[lane] = min(narrowest[lane] ?? widths.width(lane), widths.width(lane))
        }
    }

    func painted() -> Int {
        guard let host = stage?.host, let picture = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return 0 }
        host.cacheDisplay(in: host.bounds, to: picture)
        let measure = desk.measure
        let scale = Double(picture.pixelsWide) / Double(host.bounds.width)
        let left = measure.lefts(desk.widths)[LaneKind.center.index]
        let top = measure.strip + Tokens.Size.headerHeight
        let right = min(picture.pixelsWide, Int((left + desk.widths.width(.center)) * scale))
        let bottom = min(picture.pixelsHigh, Int((measure.strip + measure.laneHeight(desk.window)) * scale))
        let levels = Tokens.Count.acceptanceLevels
        var shades = Set<Int>()
        for y in stride(from: Int(top * scale), to: bottom, by: 2) {
            for x in stride(from: Int(left * scale), to: right, by: 2) {
                guard let color = picture.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let parts = [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * CGFloat(levels - 1)).rounded()) }
                shades.insert(parts.reduce(0) { $0 * levels + $1 })
            }
        }
        return shades.count
    }

    func rest(_ seconds: Double? = nil) async throws {
        try await Task.sleep(for: .seconds(seconds ?? scenario.settle))
        stage?.host.layoutSubtreeIfNeeded()
    }

    func until(_ seconds: Double?, _ condition: () -> Bool) async throws {
        let deadline = Date.now.addingTimeInterval(seconds ?? scenario.timeout)
        while !condition() {
            guard Date.now < deadline else { throw Failure(description: "timeout") }
            try await Task.sleep(for: .seconds(Tokens.Duration.acceptancePoll))
        }
    }

    private func play(_ step: AcceptanceScenario.Step) async -> AcceptanceStep {
        var failure: String?
        do {
            try await perform(step)
            try await rest()
        } catch {
            failure = String(describing: error)
        }
        let checks = (step.expect ?? []).map { probe($0, area: step.area) }
        return AcceptanceStep(title: step.title, about: step.about ?? "", photos: await photos(step.title), checks: checks, failure: failure)
    }

    private func tour(_ step: AcceptanceScenario.Step) async -> [AcceptanceStep] {
        var done: [AcceptanceStep] = []
        for entry in desk.directory.areas {
            var failure: String?
            desk.select(entry.id)
            do {
                try await rest()
            } catch {
                failure = String(describing: error)
            }
            let name = entry.label(texts.string)
            let checks = (step.expect ?? []).map { probe($0, area: entry.id) }
            let title = texts.format("shell.join.pair", step.title, name)
            done.append(AcceptanceStep(title: title, about: step.about ?? "", photos: await photos(title), checks: checks, failure: failure))
        }
        return done
    }

    private func photos(_ title: String) async -> [AcceptanceShot] {
        guard let stage else { return [] }
        shots += 1
        var taken: [AcceptanceShot] = []
        for (index, theme) in scenario.themes.enumerated() {
            let dark = theme == Self.darkTheme
            if index > 0 || dark != (scenario.themes.first == Self.darkTheme) {
                paint(dark: dark)
                try? await rest()
            }
            let file = String(format: "%02d", shots) + "-" + Self.slug(title) + "-" + Self.slug(theme) + ".png"
            do {
                try PartsSheet.capture(stage.host, size: stage.host.bounds.size, scale: scenario.scale, to: out.appendingPathComponent(file))
                taken.append(AcceptanceShot(theme: theme, file: file))
                if let sheet = stage.window.attachedSheet?.contentView {
                    let dialog = String(format: "%02d", shots) + "-" + Self.slug(title) + "-dialog-" + Self.slug(theme) + ".png"
                    try PartsSheet.capture(sheet, size: sheet.bounds.size, scale: scenario.scale, to: out.appendingPathComponent(dialog))
                    taken.append(AcceptanceShot(theme: theme, file: dialog))
                }
            } catch {
                Self.complain(file + ": " + String(describing: error))
            }
        }
        if scenario.themes.count > 1 {
            paint(dark: scenario.themes.first == Self.darkTheme)
        }
        return taken
    }

    static func slug(_ text: String) -> String {
        let plain = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de")).lowercased()
        let parts = plain.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return parts.joined(separator: "-")
    }
}

private final class AsideWindow: NSWindow {
    static func spot(_ size: CGSize) -> CGPoint {
        let screens = NSScreen.screens.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        return CGPoint(x: screens.minX - screens.width - size.width, y: screens.minY - screens.height - size.height)
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        super.setFrame(NSRect(origin: Self.spot(frameRect.size), size: frameRect.size), display: flag)
    }

    override func setFrameOrigin(_ point: NSPoint) {
        super.setFrameOrigin(Self.spot(frame.size))
    }
}

private struct QuietAttention: AttentionPort {
    @MainActor func badge(_ count: Int) {}

    func prepare() async {}

    func announce(title: String) async {}
}
