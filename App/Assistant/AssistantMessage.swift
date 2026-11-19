import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantMessage: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let turn: ConversationTurn
    var last = false
    let retry: () -> Void
    let decide: (StockChange, ProposalDecision) -> Void
    let settle: (Proposal, ProposalDecision) -> Void
    var ask: (String) -> Void = { _ in }
    @State private var lit: Int?
    @State private var sourcesOpen = false

    private var user: Bool { turn.kind == .user }

    private var sources: [CitedSource] { CitationEngine.sources(turn.blocks) }

    var body: some View {
        VStack(alignment: user ? .trailing : .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            if !turn.blocks.isEmpty {
                blocks
            }
            if last && turn.kind == .assistant && !proposals.isEmpty {
                AssistantSuggestions(suggestions: proposals, ask: ask)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            }
            if turn.kind == .streaming && running == nil && turn.text.isEmpty {
                TextShimmer(text: appearance.text("shell.assistantMessage.thinking"), ink: surface.ink)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            }
            if turn.kind == .assistant {
                AssistantFeedback(turn: turn, last: last)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            }
            if turn.kind == .failed {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        appearance.text("shell.assistantMessage.failed")
                            .fixedSize()
                        retryButton
                    }
                    VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                        appearance.text("shell.assistantMessage.failed")
                            .fixedSize(horizontal: false, vertical: true)
                        retryButton
                    }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            }
        }
        .frame(maxWidth: .infinity, alignment: user ? .trailing : .leading)
        .padding(.leading, user ? CGFloat(Tokens.Spacing.step28) : 0)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(appearance.text(user ? "shell.assistantMessage.user" : "shell.assistantMessage.assistant"))
    }

    private var retryButton: some View {
        TextButton(label: appearance.text("shell.action.retry"), kind: surface.button, action: retry)
    }

    private var running: String? {
        guard case .running(let label) = turn.blocks.last else { return nil }
        return label
    }

    private var proposals: [String] {
        turn.blocks.flatMap { block -> [String] in
            if case .text(let value) = block { return ProseEngine.read(value).proposals }
            return []
        }
    }

    private var blocks: some View {
        let files = CitationEngine.outputs(turn.blocks)
        return VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            if user && !files.isEmpty { AssistantFiles(files: files, caption: false) }
            ForEach(Array(ActivityEngine.pieces(turn.blocks).enumerated()), id: \.offset) { _, part in
                switch part {
                case .activities(let activities): AssistantActivities(activities: activities)
                case .block(let block): piece(block)
                }
            }
            if turn.kind == .assistant && !sources.isEmpty {
                AssistantCitations(sources: sources, open: $sourcesOpen, lit: $lit)
            }
            if !user && !files.isEmpty { AssistantFiles(files: files) }
        }
        .padding(.vertical, user ? CGFloat(Tokens.Spacing.step8) : 0)
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(user ? appearance.color(surface.field) : Color.clear))
    }

    @ViewBuilder
    private func piece(_ block: TurnBlock) -> some View {
        switch block {
        case .activity:
            EmptyView()
        case .text(let value):
            if user {
                Text(verbatim: value)
                    .fixedSize(horizontal: false, vertical: true)
            } else if turn.kind == .streaming {
                StreamProse(text: value, ink: surface.ink, field: surface.field)
            } else {
                ProseColumn(prose: ProseEngine.read(value), ink: surface.ink, field: surface.field, citations: sources.count, lit: lit) { number in
                    lit = number
                    sourcesOpen = true
                }
            }
        case .draft(let draft):
            AssistantCard(draft: draft)
        case .estimate(let minNet, let maxNet, let midNet, let confidence, let evidenceCount):
            AssistantCard(kindKey: "shell.assistantCard.kind.estimate",
                          title: appearance.format("shell.assistantCard.estimateMid", Format.amount(midNet, digits: 0, locale: appearance.locale)),
                          line: appearance.format("shell.assistantCard.estimateFacts", Format.amount(minNet, digits: 0, locale: appearance.locale),
                                                  Format.amount(maxNet, digits: 0, locale: appearance.locale),
                                                  confidence.formatted(.percent.precision(.fractionLength(0)).locale(appearance.locale)),
                                                  String(evidenceCount)))
        case .breakdown(let lines):
            AssistantCard(kindKey: "shell.assistantCard.kind.estimate",
                          title: appearance.format("shell.assistantCard.breakdownLines", String(lines)), line: nil)
        case .file(let name):
            AttachmentChip(name: name, inverted: surface == .panel) { Glyph.small(.doc) }
        case .stockChange(let change):
            StockChangeCard(change: change, decide: decide)
        case .proposal(let proposal):
            ProposalCard(proposal: proposal, settle: settle)
        case .running:
            EmptyView()
        case .handout(let handout):
            HandoutCard(handout: handout)
        case .unreadable:
            appearance.text("shell.assistantCard.unreadable")
                .foregroundStyle(appearance.color(surface.ink.tertiary))
        case .sources:
            EmptyView()
        case .answerFile:
            EmptyView()
        }
    }
}
