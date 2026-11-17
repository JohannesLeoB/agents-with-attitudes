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
        let gathered = EvidenceEngine.gather(chat.turns)
        let order = Self.order(gathered.map(\.kind), front: front)
        VStack(spacing: 0) {
            LaneHead(lane: .trailing, fold: LaneFold(desk: session.desk, lane: .trailing, name: appearance.string("app.assistant.lane.trailing"))) {
                HeaderTitle(text: appearance.text("app.assistant.lane.trailing"))
            }
            CardStack(order: order, overviewOpen: false) { kind, depth in
                if let evidence = gathered.first(where: { $0.kind == kind }) {
                    EvidenceCard(session: session, evidence: evidence, depth: depth, last: depth == order.count - 1) { front = kind }
                }
            } overview: {
                EmptyView()
            }
        }
        .environment(\.assistantSurface, .lane)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: chat.currentID) { front = nil }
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
        }
    }

    static func titleKey(_ kind: Evidence.Kind) -> String {
        switch kind {
        case .sources: "assistant.evidence.sources"
        case .proposals: "assistant.evidence.proposals"
        case .files: "assistant.evidence.files"
        case .estimate: "assistant.evidence.estimate"
        case .mail: "assistant.evidence.mail"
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
        }
    }

    @ViewBuilder
    private var sources: some View {
        if !evidence.links.isEmpty {
            SectionHead(text: appearance.text("assistant.evidence.links"), detail: Text(verbatim: Format.number(evidence.links.count)))
            ForEach(evidence.links, id: \.url) { source in
                if let url = URL(string: source.url) {
                    EvidenceLine(glyph: .link, title: source.title.isEmpty ? source.host : source.title, meta: source.host) {
                        NSWorkspace.shared.open(url)
                    }
                    .help(source.url)
                }
            }
        }
        if !evidence.reads.isEmpty {
            SectionHead(text: appearance.text("assistant.evidence.reads"), detail: Text(verbatim: Format.number(evidence.reads.count)))
            ForEach(Array(evidence.reads.enumerated()), id: \.offset) { _, read in
                EvidenceLine(glyph: .eye, title: read, meta: nil, action: nil)
            }
        }
    }

    @ViewBuilder
    private var proposals: some View {
        ForEach(evidence.changes) { change in
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                StockChangeCard(change: change, decide: session.decideStock)
                ForEach(change.fields.keys.sorted(), id: \.self) { key in
                    EvidenceValue(label: key, value: change.fields[key] ?? "")
                }
                if let host = change.sourceHost, let source = change.source, let url = URL(string: source) {
                    EvidenceLine(glyph: .link, title: appearance.format("shell.assistantCard.stockSource", host), meta: nil) {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
        ForEach(Array(evidence.drafts.enumerated()), id: \.offset) { _, draft in
            AssistantCard(draft: draft)
        }
    }

    @ViewBuilder
    private var files: some View {
        ForEach(evidence.files, id: \.self) { name in
            EvidenceLine(glyph: .doc, title: name, meta: nil, action: nil)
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

    static func amount(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}

struct EvidenceLine: View {
    @Environment(\.appearance) private var appearance
    let glyph: Icon
    let title: String
    let meta: String?
    let action: (() -> Void)?
    @State private var hovering = false

    var body: some View {
        HStack(spacing: Raster.markGap) {
            Mark(.icon(glyph))
            Text(verbatim: title)
                .designText(\.ink, size: Tokens.TextSize.body)
                .underline(action != nil && hovering)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let meta {
                Text(verbatim: meta)
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: Raster.row)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { action?() }
        .pointerStyle(action == nil ? nil : .link)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(action == nil ? [] : .isLink)
    }
}

struct EvidenceValue: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat(Tokens.Spacing.step8)) {
            Text(verbatim: label)
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .frame(width: CGFloat(Tokens.Size.mailLaneMinimumLeft) / 2, alignment: .leading)
            Text(verbatim: value)
                .designText(\.ink, size: Tokens.TextSize.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
    }
}
