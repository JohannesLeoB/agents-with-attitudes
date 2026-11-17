import Foundation

enum DriveFolders {
    static func base(_ scope: ToolScope, root: @Sendable () -> String?) -> String? {
        scope.driveFolderID ?? root().flatMap { $0.isEmpty ? nil : $0 }
    }

    static func child(_ query: String, in folderID: String, drive: any DrivePort) async throws -> DriveEntry? {
        let needle = query.lowercased()
        return try await drive.list(folderID: folderID).first { $0.isFolder && $0.name.lowercased().contains(needle) }
    }
}

public struct ListFolderTool: ToolPort {
    static let rowLimit = 30

    private let drive: any DrivePort
    private let root: @Sendable () -> String?

    public init(drive: any DrivePort, root: @escaping @Sendable () -> String?) {
        self.drive = drive
        self.root = root
    }

    public var name: String { "list_drive_folder" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .drive }
    public var kit: ToolKit { .files }
    public var manifestID: String { "DRIVE_ASSISTANT_LIST" }
    public var parameters: [ToolParameter] { [ToolParameter("subfolder")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let folderID = DriveFolders.base(scope, root: root) else { return .failure("assistant.drive.noFolder") }
        let filter = input.text("subfolder").lowercased()
        do {
            var files = try await drive.list(folderID: folderID)
            var subfolder: String?
            if filter.isEmpty == false {
                guard let sub = files.first(where: { $0.isFolder && $0.name.lowercased().contains(filter) }) else {
                    let folders = files.filter(\.isFolder).map(\.name).joined(separator: ", ")
                    return ToolResult(.make("assistant.drive.subfolderMissing", filter, folders))
                }
                files = try await drive.list(folderID: sub.id)
                subfolder = sub.name
            }
            return format(files, subfolder: subfolder)
        } catch PortFailure.notConnected {
            return .failure("assistant.drive.notConnected")
        } catch {
            return .failure("assistant.drive.failed", PortFailure.detail(of: error))
        }
    }

    private func format(_ files: [DriveEntry], subfolder: String?) -> ToolResult {
        guard files.isEmpty == false else {
            return ToolResult(subfolder.map { .make("assistant.drive.emptySub", $0) } ?? .make("assistant.drive.emptyRoot"))
        }
        let header: Phrase = subfolder.map { .make("assistant.drive.headerSub", $0, String(files.count)) }
            ?? .make("assistant.drive.headerRoot", String(files.count))
        var lines = [header]
        for file in files.prefix(Self.rowLimit) {
            let day = file.modifiedAt.map { " \u{2014} " + ListingEngine.shortDay($0) } ?? ""
            lines.append(.raw("\u{2022} \(file.name) [\(file.typeLabel)]\(day)"))
        }
        if files.count > Self.rowLimit { lines.append(.make("assistant.drive.more", String(files.count - Self.rowLimit))) }
        return ToolResult(lines: lines)
    }
}

public struct ListDocumentsTool: ToolPort {
    private let receipts: any ReceiptPort

    public init(receipts: any ReceiptPort) {
        self.receipts = receipts
    }

    public var name: String { "list_receipts" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .drive }
    public var kit: ToolKit { .files }
    public var documented: Bool { false }
    public var parameters: [ToolParameter] { [ToolParameter("project")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("project").lowercased()
        let all = await receipts.receipts()
        let match = query.isEmpty ? all : all.filter {
            $0.projectNumber.lowercased().contains(query)
                || $0.number.lowercased().contains(query)
                || ($0.customerName?.lowercased().contains(query) ?? false)
        }
        guard match.isEmpty == false else {
            return ToolResult(query.isEmpty ? .make("assistant.receipts.none") : .make("assistant.receipts.noMatch", query))
        }
        let rows: [Phrase] = match.sorted { $0.createdAt > $1.createdAt }.prefix(ListingEngine.rowLimit).map { entry in
            var text = "\u{2022} \(entry.kind) \(entry.number) | \(entry.projectNumber)"
            if let customer = entry.customerName, customer.isEmpty == false { text += " | \(customer)" }
            return .raw(text + " | \(ListingEngine.day(entry.createdAt))")
        }
        return ToolResult(lines: ListingEngine.clip(rows, total: match.count))
    }
}

public struct ReadDriveFileTool: ToolPort {
    private let drive: any DrivePort
    private let root: @Sendable () -> String?

    public init(drive: any DrivePort, root: @escaping @Sendable () -> String?) {
        self.drive = drive
        self.root = root
    }

    public var name: String { "read_drive_file" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .drive }
    public var kit: ToolKit { .files }
    public var manifestID: String { "DRIVE_FILE_READ" }
    public var parameters: [ToolParameter] { [ToolParameter("file", required: true), ToolParameter("project")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let fileName = input.text("file")
        guard fileName.isEmpty == false else { return .failure("assistant.file.whichFile") }
        guard var folderID = DriveFolders.base(scope, root: root) else { return .failure("assistant.drive.noFolder") }
        let query = input.text("project")
        do {
            if query.isEmpty == false {
                guard let folder = try await DriveFolders.child(query, in: folderID, drive: drive) else {
                    return .failure("assistant.offers.projectMissing", query)
                }
                folderID = folder.id
            }
            guard let file = try await drive.findFile(named: fileName, in: folderID) else {
                return .failure("assistant.file.notFound", fileName)
            }
            guard let text = try await drive.text(of: file) else {
                return ToolResult(.make("assistant.file.noText", file.name))
            }
            return ToolResult(lines: [.make("assistant.file.content", file.name), .raw(""), .raw(text)])
        } catch PortFailure.notConnected {
            return .failure("assistant.file.noAccess")
        } catch {
            return .failure("assistant.file.readFailed", PortFailure.detail(of: error))
        }
    }
}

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
            var text = "\u{2022} \(offer.file.name) [\(offer.typeLabel)]"
            if let number = offer.documentNumber { text += " \u{00B7} \(number)" }
            if let date = offer.file.modifiedAt { text += " \u{00B7} \(ListingEngine.shortDay(date))" }
            return .raw(text)
        }
    }

    static func links(_ offers: [OfferListing.Offer], direction: String) -> [DriveLink] {
        offers.prefix(cardLimit).map { offer in
            var parts: [Phrase] = [.make(direction), .raw(" \u{00B7} \(offer.typeLabel)")]
            if let date = offer.file.modifiedAt { parts.append(.raw(" \u{00B7} \(ListingEngine.shortDay(date))")) }
            return DriveLink(id: offer.file.id, name: offer.file.name, mimeType: offer.file.mimeType,
                             webViewLink: offer.file.webViewLink, subtitle: .join(parts, ""))
        }
    }
}
