import Foundation

public enum EvidenceEngine {
    public static func gather(_ turns: [ConversationTurn], steps: [Step] = []) -> [Evidence] {
        var found: [Evidence.Kind: Evidence] = [:]
        var latest: [Evidence.Kind: Int] = [:]
        func add(_ kind: Evidence.Kind, at index: Int, _ edit: (inout Evidence) -> Void) {
            var evidence = found[kind] ?? Evidence(kind: kind)
            edit(&evidence)
            found[kind] = evidence
            latest[kind] = index
        }
        for (index, turn) in turns.enumerated() {
            for block in turn.blocks {
                switch block {
                case .activity(let label, _, _):
                    if turn.kind != .user { add(.sources, at: index) { $0.reads.append(label) } }
                case .sources(let sources):
                    add(.sources, at: index) { evidence in
                        for source in sources where !evidence.links.contains(where: { $0.url == source.url }) { evidence.links.append(source) }
                    }
                case .stockChange(let change):
                    add(.proposals, at: index) { evidence in
                        evidence.changes.removeAll { $0.id == change.id }
                        evidence.changes.append(change)
                    }
                case .proposal(let proposal):
                    add(.proposals, at: index) { evidence in
                        evidence.proposals.removeAll { $0.id == proposal.id }
                        evidence.proposals.append(proposal)
                    }
                case .draft(let draft):
                    if draft.kind == .mail {
                        add(.mail, at: index) { $0.drafts.append(draft) }
                    } else {
                        add(.proposals, at: index) { $0.drafts.append(draft) }
                    }
                case .file(let name):
                    add(.files, at: index) { evidence in if !evidence.files.contains(name) { evidence.files.append(name) } }
                case .answerFile(let file):
                    add(.files, at: index) { evidence in if !evidence.answers.contains(file) { evidence.answers.append(file) } }
                case .handout(let handout):
                    add(.files, at: index) { $0.handouts.append(handout) }
                case .estimate(let low, let high, _, _, _):
                    add(.estimate, at: index) { $0.ranges.append(EstimateRange(low: low, high: high)) }
                case .breakdown(let lines):
                    add(.estimate, at: index) { $0.lines = lines }
                case .text, .unreadable, .running:
                    continue
                }
            }
        }
        if steps.isEmpty == false { add(.steps, at: turns.count) { $0.steps = steps } }
        return Evidence.Kind.allCases.compactMap { found[$0] }.sorted { (latest[$0.kind] ?? 0) < (latest[$1.kind] ?? 0) }
    }

    public static func files(_ turns: [ConversationTurn]) -> [AnswerFile] {
        var found: [AnswerFile] = []
        for turn in turns {
            for block in turn.blocks {
                guard case .answerFile(let file) = block, found.contains(where: { $0.id == file.id }) == false else { continue }
                found.append(file)
            }
        }
        return found
    }
}
