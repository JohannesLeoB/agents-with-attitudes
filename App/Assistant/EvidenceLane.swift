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

    private var chat: ChatState { session.chat }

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
