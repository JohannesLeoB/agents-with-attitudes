import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct EvidenceLane: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    @State private var front: Evidence.Kind?

    private var chat: ChatState { session.conversation }

    var body: some View {
        let stripped = !session.conversationFiles.isEmpty
        let gathered = EvidenceEngine.gather(chat.turns, steps: chat.current?.steps ?? []).compactMap { evidence in
            Self.beside(stripped, evidence)
        }
        let order = Self.order(gathered.map(\.kind), front: front)
        VStack(spacing: 0) {
            if let file = chat.preview {
                AnswerFileCard(session: session, file: file)
                    .id(file)
            } else {
                LaneHead(lane: .trailing, fold: LaneFold(desk: session.desk, lane: .trailing, name: appearance.string("area.assistant.lane.trailing"))) {
                    HeaderTitle(text: appearance.text("area.assistant.lane.trailing"))
                }
                CardStack(order: order, overviewOpen: false) { kind, depth in
                    if let evidence = gathered.first(where: { $0.kind == kind }) {
                        EvidenceCard(session: session, evidence: evidence, depth: depth, last: depth == order.count - 1) { front = kind }
                    }
                } overview: {
                    EmptyView()
                }
            }
            if stripped {
                ConversationFileStrip(session: session)
            }
        }
        .environment(\.assistantSurface, .lane)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: chat.currentID) { front = nil }
    }

    static func beside(_ stripped: Bool, _ evidence: Evidence) -> Evidence? {
        guard stripped, evidence.kind == .files else { return evidence }
        var rest = evidence
        rest.answers = []
        return rest.count == 0 ? nil : rest
    }

    static func order(_ kinds: [Evidence.Kind], front: Evidence.Kind?) -> [Evidence.Kind] {
        guard let front, kinds.contains(front) else { return kinds }
        return kinds.filter { $0 != front } + [front]
    }

    static func glyph(_ kind: Evidence.Kind) -> Icon {
        switch kind {
        case .sources: .link
        case .proposals: .check
        case .files: .doc
        case .estimate: .tag
        case .mail: .envelope
        case .steps: .list
        }
    }

    static func titleKey(_ kind: Evidence.Kind) -> String {
        switch kind {
        case .sources: "assistant.evidence.sources"
        case .proposals: "assistant.evidence.proposals"
        case .files: "assistant.evidence.files"
        case .estimate: "assistant.evidence.estimate"
        case .mail: "assistant.evidence.mail"
        case .steps: "assistant.evidence.steps"
        }
    }
}

struct EvidenceCard: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let evidence: Evidence
    let depth: Int
    let last: Bool
    let bring: () -> Void

    var body: some View {
        CardFace(depth: depth, lacquered: true, last: last, bring: bring) { ink in
            CardHeader(front: depth == 0, ink: ink) {
                Glyph(EvidenceLane.glyph(evidence.kind))
            } title: {
                appearance.text(EvidenceLane.titleKey(evidence.kind))
                    .designText(size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } meta: {
                Text(verbatim: Format.number(evidence.count))
                    .font(.face(Tokens.TextSize.small))
                    .foregroundStyle(ink)
                    .monospacedDigit()
                    .opacity(CardStackEngine.metaOpacity(depth: depth))
            } trailing: {
                EmptyView()
            }
        } content: {
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
                    content
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.vertical, CGFloat(Tokens.Spacing.step12))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch evidence.kind {
        case .sources: sources
        case .proposals: proposals
        case .files: files
        case .estimate: estimate
        case .mail: mail
        case .steps: steps
        }
    }

    @ViewBuilder
    private var sources: some View {
        if !evidence.links.isEmpty {
            SectionHead(text: appearance.text("assistant.evidence.links"), detail: Text(verbatim: Format.number(evidence.links.count)))
            ForEach(evidence.links, id: \.url) { source in
                if let url = URL(string: source.url) {
                    LinkLine(glyph: .link, title: source.title.isEmpty ? source.host : source.title, meta: source.host) {
                        NSWorkspace.shared.open(url)
                    }
                    .help(source.url)
                }
            }
        }
        if !evidence.reads.isEmpty {
            SectionHead(text: appearance.text("assistant.evidence.reads"), detail: Text(verbatim: Format.number(evidence.reads.count)))
            ForEach(Array(evidence.reads.enumerated()), id: \.offset) { _, read in
                LinkLine(glyph: .eye, title: read)
            }
        }
    }

    @ViewBuilder
    private var proposals: some View {
        ForEach(evidence.changes) { change in
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                StockChangeCard(change: change, decide: session.decideStock)
                let keys = change.fields.keys.sorted()
                ForEach(keys, id: \.self) { key in
                    FieldRow(label: Text(verbatim: key), line: key != keys.last) {
                        Text(verbatim: change.fields[key] ?? "")
                            .designText(\.ink, size: Tokens.TextSize.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let host = change.sourceHost, let source = change.source, let url = URL(string: source) {
                    LinkLine(glyph: .link, title: appearance.format("shell.assistantCard.stockSource", host)) {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
        ForEach(evidence.proposals) { proposal in
            ProposalCard(proposal: proposal, settle: session.settleProposal)
        }
        ForEach(Array(evidence.drafts.enumerated()), id: \.offset) { _, draft in
            AssistantCard(draft: draft)
        }
    }

    @ViewBuilder
    private var files: some View {
        ForEach(evidence.answers) { file in
            LinkLine(glyph: .doc, title: file.name, meta: appearance.string("shell.answerFile.open")) { session.preview(file) }
        }
        ForEach(evidence.files, id: \.self) { name in
            LinkLine(glyph: .doc, title: name)
        }
        ForEach(Array(evidence.handouts.enumerated()), id: \.offset) { _, handout in
            HandoutCard(handout: handout)
        }
    }

    @ViewBuilder
    private var estimate: some View {
        ForEach(Array(evidence.ranges.enumerated()), id: \.offset) { _, range in
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                appearance.text("assistant.evidence.range")
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                Text(verbatim: appearance.format("shell.assistantCard.estimateRange", Self.amount(range.low), Self.amount(range.high)))
                    .typeStyle(Tokens.TextStyle.title)
                    .foregroundStyle(appearance.color(\.ink))
            }
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
        }
        if evidence.lines > 0 {
            Text(verbatim: appearance.format("shell.assistantCard.breakdownLines", String(evidence.lines)))
                .designText(\.inkSecondary, size: Tokens.TextSize.body)
        }
    }

    @ViewBuilder
    private var mail: some View {
        ForEach(Array(evidence.drafts.enumerated()), id: \.offset) { _, draft in
            AssistantCard(draft: draft)
        }
    }

    @ViewBuilder
    private var steps: some View {
        ForEach(Array(evidence.steps.enumerated()), id: \.offset) { _, step in
            LinkLine(glyph: Self.glyph(step.state), title: step.text)
                .opacity(step.state == .done ? Tokens.Opacity.disabled : 1)
                .help(Text(verbatim: step.text))
        }
    }

    static func glyph(_ state: Step.State) -> Icon {
        switch state {
        case .pending: .minus
        case .active: .clock
        case .done: .tick
        }
    }

    static func amount(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}
