import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct EvidenceCard: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let evidence: Evidence
    let depth: Int
    let last: Bool
    let bring: () -> Void

    var body: some View {
        CardFace(depth: depth, lacquered: true, last: last, bring: bring) { ink in
            CardHeader(front: depth == 0, ink: ink, depth: depth) {
                Glyph(EvidenceLane.glyph(evidence.kind))
            } title: {
                appearance.text(EvidenceLane.titleKey(evidence.kind))
                    .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } meta: {
                Text(verbatim: Format.number(evidence.count))
                    .monospacedDigit()
            } trailing: {
                EmptyView()
            }
        } content: {
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
                    content
                }
                .padding(.vertical, Raster.contentTop)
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
            BlockHead(text: appearance.text("assistant.evidence.links"), detail: Text(verbatim: Format.number(evidence.links.count)))
            ForEach(evidence.links, id: \.url) { source in
                if let url = URL(string: source.url) {
                    LinkLine(glyph: .link, title: source.title.isEmpty ? source.host : source.title, meta: source.host) {
                        NSWorkspace.shared.open(url)
                    }
                    .help(source.url)
                    .padding(.horizontal, Raster.markEdge)
                }
            }
        }
        if !evidence.reads.isEmpty {
            BlockHead(text: appearance.text("assistant.evidence.reads"), detail: Text(verbatim: Format.number(evidence.reads.count)))
            ForEach(Array(evidence.reads.enumerated()), id: \.offset) { _, read in
                LinkLine(glyph: .eye, title: read)
                    .padding(.horizontal, Raster.markEdge)
            }
        }
    }

    @ViewBuilder
    private var proposals: some View {
        ForEach(evidence.changes) { change in
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                StockChangeCard(change: change, decide: session.decideStock)
                    .padding(.horizontal, Raster.listInset)
                let keys = change.fields.keys.sorted()
                ForEach(keys, id: \.self) { key in
                    FieldRow(label: Text(verbatim: key), line: key != keys.last) {
                        Text(verbatim: change.fields[key] ?? "")
                            .designText(\.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let host = change.sourceHost, let source = change.source, let url = URL(string: source) {
                    LinkLine(glyph: .link, title: appearance.format("shell.assistantCard.stockSource", host)) {
                        NSWorkspace.shared.open(url)
                    }
                    .padding(.horizontal, Raster.markEdge)
                }
            }
        }
        ForEach(evidence.proposals) { proposal in
            ProposalCard(proposal: proposal, settle: session.settleProposal)
                .padding(.horizontal, Raster.listInset)
        }
        ForEach(Array(evidence.drafts.enumerated()), id: \.offset) { _, draft in
            AssistantCard(draft: draft)
                .padding(.horizontal, Raster.listInset)
        }
    }

    @ViewBuilder
    private var files: some View {
        ForEach(evidence.answers) { file in
            LinkLine(glyph: .doc, title: file.name, meta: appearance.string("shell.answerFile.open")) { session.preview(file) }
                .padding(.horizontal, Raster.markEdge)
        }
        ForEach(evidence.files, id: \.self) { name in
            LinkLine(glyph: .doc, title: name)
                .padding(.horizontal, Raster.markEdge)
        }
        ForEach(Array(evidence.handouts.enumerated()), id: \.offset) { _, handout in
            HandoutCard(handout: handout)
                .padding(.horizontal, Raster.listInset)
        }
    }

    private func euros(_ value: Double) -> String {
        appearance.format("assistant.evidence.euros", Format.amount(value, digits: 0, locale: appearance.locale))
    }

    @ViewBuilder
    private var estimate: some View {
        ForEach(Array(evidence.ranges.enumerated()), id: \.offset) { _, range in
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                appearance.text("assistant.evidence.range")
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                PriceBand(from: Text(verbatim: euros(range.low)), note: appearance.text("assistant.evidence.net"), to: Text(verbatim: euros(range.high)),
                          start: 0, share: 1)
            }
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
            .padding(.horizontal, Raster.markEdge)
        }
        if evidence.lines > 0 {
            Text(verbatim: appearance.count("shell.assistantCard.breakdownLines", evidence.lines))
                .designText(\.inkSecondary)
                .padding(.horizontal, Raster.markEdge)
        }
    }

    @ViewBuilder
    private var mail: some View {
        ForEach(Array(evidence.drafts.enumerated()), id: \.offset) { _, draft in
            AssistantCard(draft: draft)
                .padding(.horizontal, Raster.listInset)
        }
    }

    @ViewBuilder
    private var steps: some View {
        ForEach(Array(evidence.steps.enumerated()), id: \.offset) { _, step in
            LinkLine(glyph: Self.glyph(step.state), title: step.text)
                .opacity(step.state == .done ? Tokens.Opacity.past : 1)
                .help(Text(verbatim: step.text))
                .padding(.horizontal, Raster.markEdge)
        }
    }

    static func glyph(_ state: Step.State) -> Icon {
        switch state {
        case .pending: .minus
        case .active: .clock
        case .done: .tick
        }
    }
}
