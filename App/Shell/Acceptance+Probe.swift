import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell

extension Acceptance {
    static let filesMark = "files"
    static let arrow = " > "
    static let gap = " | "
    static let skipped = "-"
    static let ownHead = "*"

    func probe(_ expectation: AcceptanceScenario.Expectation, area: String?) -> AcceptanceCheck {
        let wanted = expectation.equals?.description ?? ""
        let title = expectation.title ?? expectation.check
        func equal(_ actual: String) -> AcceptanceCheck {
            AcceptanceCheck(check: expectation.check, title: title, expected: wanted, actual: actual, pass: actual == wanted)
        }
        func verdict(_ expected: String, _ actual: String, _ pass: Bool) -> AcceptanceCheck {
            AcceptanceCheck(check: expectation.check, title: title, expected: expected, actual: actual, pass: pass)
        }
        let turn = answer
        switch expectation.check {
        case "stateLine":
            return equal(stateLine())
        case "stateLineSeen":
            let order = expectation.sequence ?? []
            return verdict(order.joined(separator: Self.arrow), seen.joined(separator: Self.arrow), Self.passes(order, through: seen))
        case "draft":
            return equal(chat.draft)
        case "steps":
            return equal(String(activities(turn).count))
        case "stepTimes":
            let times = activities(turn).map { $0.seconds.map { String(format: "%.4f", $0) } ?? Self.no }
            let pass = !times.isEmpty && activities(turn).allSatisfy { ($0.seconds ?? 0) > 0 }
            return verdict(wanted, times.joined(separator: Self.gap), pass)
        case "sources":
            return equal(String(turn.map { CitationEngine.sources($0.blocks).count } ?? 0))
        case "suggestions":
            return equal(String(suggestions(turn).count))
        case "fileCards":
            return equal(String(turn.map { CitationEngine.outputs($0.blocks).count } ?? 0))
        case "files":
            return equal(String(session.conversationFiles.count))
        case "fileStrip":
            return equal(ConversationFileStrip.position(session, appearance: texts))
        case "rail":
            return equal(rail())
        case "orb":
            return equal(session.orbMood.map { String(describing: $0) } ?? Self.no)
        case "rating":
            return equal(turn?.feedback?.rawValue ?? Self.no)
        case "blob":
            return equal(desk.mode?.rawValue ?? Self.no)
        case "area":
            let expected = area ?? wanted
            let shades = painted()
            let shown = desk.currentID == expected && desk.current != nil && session.panes[expected] != nil
            return verdict(expected, desk.currentID + Self.gap + String(shades), shown && shades >= Tokens.Count.acceptanceShades)
        case "laneWidths":
            let all = LaneKind.allCases.map { narrowest[$0] ?? desk.widths.width($0) }
            let floor = desk.measure.foldedWidth
            return verdict(Format.number(Int(floor)), all.map { Format.number(Int($0.rounded())) }.joined(separator: Self.gap),
                           all.allSatisfy { $0.rounded() >= floor.rounded() })
        case "headTitles":
            let titles = headTitles()
            return verdict(wanted, titles.map { $0 ?? Self.skipped }.joined(separator: Self.gap), titles.allSatisfy { $0.map { !$0.isEmpty } ?? true })
        case "network":
            return equal(String(OfflineNetwork.requests.count))
        default:
            return verdict(wanted, expectation.check, false)
        }
    }

    static func passes(_ order: [String], through seen: [String]) -> Bool {
        var rest = seen[...]
        for wanted in order {
            guard let index = rest.firstIndex(where: { $0.hasPrefix(wanted) }) else { return false }
            rest = rest[rest.index(after: index)...]
        }
        return true
    }

    private func activities(_ turn: ConversationTurn?) -> [TurnActivity] {
        ActivityEngine.pieces(turn?.blocks ?? []).flatMap { piece -> [TurnActivity] in
            if case .activities(let activities) = piece { return activities }
            return []
        }
    }

    private func suggestions(_ turn: ConversationTurn?) -> [String] {
        (turn?.blocks ?? []).flatMap { block -> [String] in
            if case .text(let value) = block { return ProseEngine.read(value).proposals }
            return []
        }
    }

    private func rail() -> String {
        guard desk.widths.width(.trailing) < desk.measure.foldThreshold else { return Self.no }
        let height = desk.measure.laneHeight(desk.window)
        let rail = AssistantRail(session: session, lane: .trailing, height: height)
        return rail.marks.first { $0.id == Self.filesMark }?.count ?? Self.no
    }

    private func headTitles() -> [String?] {
        let pane = session.panes[desk.currentID]
        return LaneKind.allCases.map { lane in
            guard desk.widths.width(lane) >= desk.measure.foldThreshold else { return nil }
            guard !(pane?.ownsHead(lane) ?? false) else { return Self.ownHead }
            guard let title = DeskLane.headTitle(pane, lane: lane, key: DeskLane.titleKey(desk.current, lane: lane)) else { return nil }
            let text = title.string(texts)
            if case .key(let raw) = title, text == raw { return "" }
            return text
        }
    }
}
