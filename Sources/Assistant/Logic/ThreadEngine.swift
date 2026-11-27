import Core
import Foundation
import os

enum ThreadEngine {
    static func turns(_ messages: [Message]) -> [ConversationTurn] {
        messages.map(turn)
    }

    static func turn(_ message: Message) -> ConversationTurn {
        let failure: String? = if case .failed(let reason) = message.status { reason } else { nil }
        var blocks = message.blocks.flatMap(blocks).filter { block in
            guard case .text(let value) = block else { return true }
            return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false && value != failure
        }
        if message.role == .user {
            blocks = blocks.filter(\.isFile) + blocks.filter { $0.isFile == false }
        }
        return ConversationTurn(id: message.id, kind: kind(message, failed: failure != nil), blocks: blocks, feedback: message.feedback)
    }

    static func kind(_ message: Message, failed: Bool) -> ConversationTurn.Kind {
        if failed { return .failed }
        if message.status == .streaming { return .streaming }
        return message.role == .user ? .user : .assistant
    }

    static func blocks(_ block: ContentBlock) -> [TurnBlock] {
        switch block {
        case .text(let value): [.text(value)]
        case .toolUse, .toolResult: []
        case .toolActivity(let label, let isError): [.activity(label: label, failed: isError, seconds: nil)]
        case .toolStep(let label, let isError, let seconds): [.activity(label: label, failed: isError, seconds: seconds)]
        case .calendarLink(let url): [.draft(DraftSummary(kind: .calendar, title: URL(string: url)?.host() ?? url, link: URL(string: url)))]
        case .contactDraft(let draft): [.draft(DraftSummary(kind: .contact, title: draft.displayName, line: draft.organization ?? draft.email))]
        case .driveFiles(let links): links.map { .file($0.name) }
        case .estimate(_, _, let minNet, let maxNet, let midNet, let confidence, let evidenceCount):
            [.estimate(minNet: minNet, maxNet: maxNet, midNet: midNet, confidence: confidence, evidenceCount: evidenceCount)]
        case .estimateBreakdown(_, let lines, _): [.breakdown(lines: lines.count)]
        case .taskChangeDraft(let draft): [.draft(DraftSummary(kind: .task, title: draft.taskName, line: draft.projectNumber))]
        case .appointmentDraft(let draft): [.draft(DraftSummary(kind: .appointment, title: draft.title, line: draft.location))]
        case .fileDraft(let draft): [.draft(DraftSummary(kind: .file, title: draft.fileName, line: draft.projectNumber))]
        case .stockChange(let change): [.stockChange(change)]
        case .proposal(let proposal): [.proposal(proposal)]
        case .toolRunning(let label): [.running(label)]
        case .handout(let handout): [.handout(handout)]
        case .image(let ref), .document(let ref): [.answerFile(AnswerFile(name: ref.fileName, place: .attachment(ref)))]
        case .unreadable: [.unreadable]
        case .verbatim: []
        case .sources(let sources): [.sources(sources)]
        case .answerFile(let file): [.answerFile(file)]
        }
    }

    static func attachmentPaths(_ messages: [Message]) -> Set<String> {
        var paths = Set<String>()
        for block in messages.flatMap(\.blocks) {
            switch block {
            case .image(let ref), .document(let ref): paths.insert(ref.relativePath)
            case .proposal(let proposal): if case .formFill(let fill) = proposal.action { paths.insert(fill.file.relativePath) }
            default: break
            }
        }
        return paths
    }

    static func attachments(_ message: Message) -> [AttachmentRef] {
        message.blocks.compactMap { block in
            switch block {
            case .image(let ref), .document(let ref): ref
            default: nil
            }
        }
    }
}
