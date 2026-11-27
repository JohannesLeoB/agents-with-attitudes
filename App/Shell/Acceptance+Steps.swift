import AppKit
import Chrome
import Design
import SwiftUI
import Hub
import Mail
import Draws
import Project
import Assistant
import Shell
import Stash
import SwiftData

extension Acceptance {
    var answer: ConversationTurn? {
        chat.turns.last { $0.kind == .assistant || $0.kind == .failed }
    }

    func perform(_ step: AcceptanceScenario.Step) async throws {
        switch step.action {
        case "openBlob":
            if !desk.assistantOpen { desk.toggleAssistant() }
        case "closeBlob":
            desk.close()
        case "escape":
            guard let window = stage?.window else { throw Failure(description: "escape") }
            (window.firstResponder ?? window).doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            try await rest(step.seconds)
        case "type":
            chat.draft = step.text ?? ""
        case "send":
            session.askAssistant()
            try await until(step.seconds) { chat.busy }
        case "waitIdle":
            try await until(step.seconds) { !chat.busy }
        case "openAssistantArea":
            session.openAssistantArea()
        case "openArea":
            guard let area = step.area, desk.directory.areas.contains(where: { $0.id == area }) else { throw Failure(description: "area " + (step.area ?? "")) }
            desk.select(area)
        case "rate":
            guard let turn = answer, let feedback = Feedback(rawValue: step.feedback ?? "") else {
                throw Failure(description: "rate " + (step.feedback ?? ""))
            }
            session.rateAnswer(turn, feedback)
        case "previewFile":
            guard !session.conversationFiles.isEmpty else { throw Failure(description: "previewFile") }
            session.openConversationFiles()
        case "fold":
            let lane = try lane(step)
            if desk.widths.width(lane) > desk.measure.foldedWidth { desk.toggleFold(lane) }
        case "unfold":
            desk.unfold(try lane(step))
        case "wait":
            try await rest(step.seconds)
        case "drawsEditor":
            guard let editor = EditorKind(rawValue: step.text ?? "") else { throw Failure(description: "drawsEditor " + (step.text ?? "")) }
            session.assembly.draws.editor = editor
        case "drawsPlace":
            let draws = session.assembly.draws
            let cabinets = draws.library()
            guard !cabinets.isEmpty else { throw Failure(description: "drawsPlace") }
            for index in 0..<(Int(step.text ?? "") ?? 1) {
                draws.place(cabinets[index % cabinets.count], zone: 0, at: draws.segments.count)
            }
        case "drawsUnderlay":
            session.assembly.draws.underlay = true
            session.assembly.draws.useUnderlay(URL(fileURLWithPath: step.text ?? ""))
            try await rest(step.seconds)
        case "settingsGroup":
            guard let group = SettingsGroup.listed.first(where: { $0.id == step.text }) else {
                throw Failure(description: "settingsGroup " + (step.text ?? ""))
            }
            session.settings.select(group, showing: step.lane)
        case "projectOpen":
            let projects = session.assembly.projects
            await projects.reload()
            guard let first = projects.projects.first else { throw Failure(description: "projectOpen") }
            desk.select("projects")
            projects.select(first.id)
        case "projectLayout":
            guard let layout = step.text.flatMap(ProjectArrangement.init(rawValue:)) else { throw Failure(description: "projectLayout") }
            desk.select("projects")
            session.assembly.projects.layout = layout
        case "scroll":
            guard let root = stage?.window.contentView, let share = step.text.flatMap(Double.init) else { throw Failure(description: "scroll") }
            let lanes = AcceptanceScroll.views(in: root).filter { $0.documentView.map { $0.frame.height > $0.visibleRect.height } ?? false }
            guard let last = lanes.max(by: { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }),
                  let document = last.documentView else { throw Failure(description: "scroll") }
            let travel = document.frame.height - last.contentView.bounds.height
            document.scroll(NSPoint(x: 0, y: travel * (document.isFlipped ? share : 1 - share)))
        case "archiveMail":
            guard let first = session.inbox.rows.first else { throw Failure(description: "archiveMail") }
            session.inbox.perform(.archive, message: first.id, undoable: true)
            try await until(step.seconds) { session.inbox.toast != nil }
        case "settingsFailure":
            session.settings.notify(SettingsState.noResponseKey, failed: true)
        case "compose":
            if let body = step.text { _ = session.inbox.compose(subject: step.area ?? "", body: body) } else { _ = session.inbox.compose() }
        case "planPreview":
            guard let window = stage?.window, let url = PlanExport.render(session.assembly.draws) else { throw Failure(description: "planPreview") }
            try? FileManager.default.copyItem(at: url, to: out.appendingPathComponent(String(format: "%02d", shots + 1) + "-" + Self.slug(step.title) + ".pdf"))
            let sheet = NSWindow(contentViewController: NSHostingController(rootView: AcceptanceSheet(session: session) {
                PrintPreview(url: url, close: {}, output: {})
            }))
            window.beginSheet(sheet) { _ in }
        case "stashItem":
            guard let host = session.areas.shelves[desk.currentID]?.current else { throw Failure(description: "stashItem") }
            if let name = step.text { host.addItem(named: name) }
            guard let item = try? host.context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)])).first else {
                throw Failure(description: "stashItem")
            }
            host.app.select(item.position)
        case "stashFolder":
            guard let shelf = session.areas.shelves[desk.currentID],
                  let item = try? shelf.current.context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)])).first else {
                throw Failure(description: "stashFolder")
            }
            let id = shelf.currentID
            let roles = step.roles ?? [:]
            item.material = roles[SourceRole.material.rawValue] ?? ""
            item.color = roles[SourceRole.color.rawValue] ?? ""
            try shelf.current.context.save()
            if shelf.needsFolder(id) {
                guard shelf.migrate(id) else { throw Failure(description: "stashFolder migrate") }
            } else {
                shelf.writeBack(id)
            }
            guard let folder = shelf.sourceFolder(of: id), let back = try? FolderSourceStore.read(folder), DatasetFileEngine.agrees(back) else {
                throw Failure(description: "stashFolder agrees")
            }
            let schema = DatasetFileEngine.schema
            let context = ModelContext(try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]))
            try DatasetFileEngine.apply(back, to: context)
            let position = item.position
            let fresh = try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.position == position })).first
            guard let fresh, fresh.material == item.material, fresh.color == item.color, !fresh.material.isEmpty else {
                throw Failure(description: "stashFolder values")
            }
        case "stashBasket":
            guard let host = session.areas.shelves[desk.currentID]?.current,
                  let items = try? host.context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)])), !items.isEmpty else {
                throw Failure(description: "stashBasket")
            }
            let basket = BasketStore.create(named: step.text ?? "", context: host.context)
            for item in items { BasketStore.add(item, to: basket, context: host.context) }
            host.app.basketTiles = step.lane == "tiles"
            host.app.workspace = .basket(basket.uid)
        case "typeInField":
            guard let window = stage?.window, let view = Self.letter(in: window.contentView) else { throw Failure(description: "typeInField") }
            window.makeFirstResponder(view)
            view.moveToEndOfDocument(nil)
            view.insertText(step.text ?? "", replacementRange: view.selectedRange())
        case "checkout":
            guard let target = session.assembly.checkout.targets.first(where: { $0.id == step.text }) else { throw Failure(description: "checkout") }
            if step.area == "projects" {
                let projects = session.assembly.projects
                await projects.reload()
                guard let first = projects.projects.first else { throw Failure(description: "checkout project") }
                projects.select(first.id)
            }
            let picture = out.appendingPathComponent("checkout.png")
            try Self.sample(picture)
            let pieces = [CheckoutPiece(picture: picture, roles: step.roles ?? [:], origin: step.title, reference: "", quantity: 2),
                          CheckoutPiece(picture: nil, roles: [:], origin: step.title, reference: "")]
            let fitting = pieces.count { target.refusal(of: $0) == nil }
            let (result, refused) = await target.take(pieces)
            let present = result.made.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
            guard result.failure == nil, result.taken == fitting, refused.values.reduce(0, +) == pieces.count - fitting, present else {
                throw Failure(description: "checkout")
            }
            for file in result.made {
                try? FileManager.default.copyItem(at: file, to: out.appendingPathComponent(file.lastPathComponent))
            }
        case "closeSheet":
            if let window = stage?.window, let sheet = window.attachedSheet { window.endSheet(sheet) }
        default:
            throw Failure(description: "do " + step.action)
        }
    }

    private static func sample(_ url: URL) throws {
        let side = CGFloat(Tokens.Size.mediaTileThumbnail)
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.gray.setFill()
            rect.fill()
            return true
        }
        guard let tiff = image.tiffRepresentation, let data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            throw Failure(description: "checkout")
        }
        try data.write(to: url)
    }

    private static func letter(in view: NSView?) -> SignatureTextView? {
        guard let view else { return nil }
        if let letter = view as? SignatureTextView { return letter }
        return view.subviews.lazy.compactMap { letter(in: $0) }.first
    }

    private func lane(_ step: AcceptanceScenario.Step) throws -> LaneKind {
        guard let lane = LaneKind(rawValue: step.lane ?? "") else { throw Failure(description: "lane " + (step.lane ?? "")) }
        return lane
    }
}

private struct AcceptanceSheet<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    let session: AppSession
    @ViewBuilder let content: Content

    var body: some View {
        content.environment(\.appearance, Appearance(dark: scheme == .dark, still: true, tempo: Appearance.tempo(session.settings.gait)))
    }
}

private enum AcceptanceScroll {
    static func views(in view: NSView) -> [NSScrollView] {
        ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(views)
    }
}
