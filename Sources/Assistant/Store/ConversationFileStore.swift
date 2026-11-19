import Core
import Foundation

public struct ConversationFileStore: Sendable {
    public struct Picked: Sendable, Equatable {
        let name: String
        let data: Data
    }

    enum Found: Sendable, Equatable {
        case picked(Picked)
        case failed(EarthFileFailure)
    }

    private let attachments: AttachmentStore
    private let files: EarthFileStore
    private let cards: any ConversationCardsPort

    public init(attachments: AttachmentStore, files: EarthFileStore, cards: any ConversationCardsPort) {
        self.attachments = attachments
        self.files = files
        self.cards = cards
    }

    func pick(_ name: String, in conversation: UUID?, earth: Bool) async -> Found {
        if let conversation {
            let refs = await cards.blocks(in: conversation).compactMap { block -> AttachmentRef? in
                switch block {
                case .image(let ref), .document(let ref): ref
                default: nil
                }
            }
            if let ref = refs.last(where: { $0.fileName.caseInsensitiveCompare(name) == .orderedSame }),
               let data = attachments.data(for: ref) {
                return .picked(Picked(name: ref.fileName, data: data))
            }
        }
        guard earth else { return .failed(.closed(name)) }
        do {
            return .picked(Picked(name: (name as NSString).lastPathComponent, data: try files.data(name)))
        } catch {
            return .failed(error)
        }
    }

    func keep(_ file: Attachment) throws -> AttachmentRef {
        try attachments.save(file)
    }
}
