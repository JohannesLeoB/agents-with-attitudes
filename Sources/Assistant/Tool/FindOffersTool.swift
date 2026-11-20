import Foundation

public struct FindOffersTool: ToolPort {
    static let textLimit = 20
    static let cardLimit = 40

    private let drive: any DrivePort
    private let root: @Sendable () -> String?

    public init(drive: any DrivePort, root: @escaping @Sendable () -> String?) {
        self.drive = drive
        self.root = root
    }

    public var name: String { "find_offers" }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .drive }
    public var kit: ToolKit { .files }
    public var manifestID: String { "DRIVE_OFFERS_FIND" }
    public var parameters: [ToolParameter] { [ToolParameter("project")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard var folderID = DriveFolders.base(scope, root: root) else { return .failure("assistant.drive.noFolder") }
        var label: String?
        let query = input.text("project")
        do {
            if query.isEmpty == false {
                guard let folder = try await DriveFolders.child(query, in: folderID, drive: drive) else {
                    return .failure("assistant.offers.projectMissing", query)
                }
                folderID = folder.id
                label = folder.name
            } else if scope.driveFolderID == nil {
                return .failure("assistant.offers.whichProject")
            }
            let listing = try await drive.offers(folderID: folderID)
            return Self.result(listing, label: label)
        } catch PortFailure.notConnected {
            return .failure("assistant.drive.notConnected")
        } catch {
            return .failure("assistant.offers.failed", PortFailure.detail(of: error))
        }
    }

    static func result(_ listing: OfferListing, label: String?) -> ToolResult {
        guard listing.incoming.isEmpty == false || listing.outgoing.isEmpty == false else {
            return ToolResult(label.map { .make("assistant.offers.emptyNamed", $0) } ?? .make("assistant.offers.emptyCurrent"))
        }
        var lines: [Phrase] = [label.map { .make("assistant.offers.headerNamed", $0) } ?? .make("assistant.offers.headerCurrent")]
        if listing.outgoing.isEmpty == false {
            lines += [.raw(""), .make("assistant.offers.outgoingHeader", String(listing.outgoing.count))]
            lines += rows(listing.outgoing)
        }
        if listing.incoming.isEmpty == false {
            lines += [.raw(""), .make("assistant.offers.incomingHeader", String(listing.incoming.count))]
            lines += rows(listing.incoming)
        }
        let links = links(listing.outgoing, direction: "assistant.offers.outgoing") + links(listing.incoming, direction: "assistant.offers.incoming")
        return ToolResult(lines: lines, cards: links.isEmpty ? [] : [.driveFiles(links)])
    }

    static func rows(_ offers: [OfferListing.Offer]) -> [Phrase] {
        offers.prefix(textLimit).map { offer in
            var tail = "]"
            if let number = offer.documentNumber { tail += " \u{00B7} \(number)" }
            if let date = offer.file.modifiedAt { tail += " \u{00B7} \(ListingEngine.shortDay(date))" }
            return .join([.raw("\u{2022} \(offer.file.name) ["), .make(offer.typeKey), .raw(tail)], "")
        }
    }

    static func links(_ offers: [OfferListing.Offer], direction: String) -> [DriveLink] {
        offers.prefix(cardLimit).map { offer in
            var parts: [Phrase] = [.make(direction), .raw(" \u{00B7} "), .make(offer.typeKey)]
            if let date = offer.file.modifiedAt { parts.append(.raw(" \u{00B7} \(ListingEngine.shortDay(date))")) }
            return DriveLink(id: offer.file.id, name: offer.file.name, mimeType: offer.file.mimeType,
                             webViewLink: offer.file.webViewLink, subtitle: .join(parts, ""))
        }
    }
}
