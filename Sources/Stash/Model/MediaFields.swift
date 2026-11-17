import Foundation

public enum MediaField: String, CaseIterable, Identifiable, Sendable {
    case tags, customer, project, rating, note

    public var id: String { rawValue }

    public var key: String { "stash.media.field." + rawValue }
}

public struct MediaFields: Equatable, Sendable {
    public static let ratingRange = 0...5

    public var tags: [String]
    public var customer: String
    public var project: String
    public var rating: Int
    public var note: String

    public init(tags: [String] = [], customer: String = "", project: String = "", rating: Int = 0, note: String = "") {
        self.tags = tags
        self.customer = customer
        self.project = project
        self.rating = min(max(rating, Self.ratingRange.lowerBound), Self.ratingRange.upperBound)
        self.note = note
    }

    public static let empty = MediaFields()

    public var isEmpty: Bool { self == .empty }

    public var tagsText: String { tags.joined(separator: ", ") }

    public static func tags(from text: String) -> [String] {
        var seen = Set<String>()
        return text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    public func value(_ field: MediaField) -> Any? {
        switch field {
        case .tags: tags.isEmpty ? nil : tags
        case .customer: customer.isEmpty ? nil : customer
        case .project: project.isEmpty ? nil : project
        case .rating: rating == 0 ? nil : rating
        case .note: note.isEmpty ? nil : note
        }
    }

    public func same(_ other: MediaFields, in field: MediaField) -> Bool {
        switch field {
        case .tags: tags == other.tags
        case .customer: customer == other.customer
        case .project: project == other.project
        case .rating: rating == other.rating
        case .note: note == other.note
        }
    }

    public func filling(from other: MediaFields) -> MediaFields {
        MediaFields(tags: tags.isEmpty ? other.tags : tags, customer: customer.isEmpty ? other.customer : customer,
                    project: project.isEmpty ? other.project : project, rating: rating == 0 ? other.rating : rating,
                    note: note.isEmpty ? other.note : note)
    }

    public init(json: [String: Any]) {
        let raw = json[MediaField.tags.rawValue]
        let tags: [String] = if let list = raw as? [Any] {
            list.compactMap { $0 as? String }
        } else if let text = raw as? String {
            Self.tags(from: text)
        } else {
            []
        }
        let stars = json[MediaField.rating.rawValue]
        let rating = (stars as? NSNumber)?.intValue ?? Int(stars as? String ?? "") ?? 0
        self.init(tags: tags, customer: json[MediaField.customer.rawValue] as? String ?? "",
                  project: json[MediaField.project.rawValue] as? String ?? "", rating: rating,
                  note: json[MediaField.note.rawValue] as? String ?? "")
    }

    public func matches(_ token: String) -> Bool {
        tags.contains { $0.localizedCaseInsensitiveContains(token) } || customer.localizedCaseInsensitiveContains(token)
            || project.localizedCaseInsensitiveContains(token) || note.localizedCaseInsensitiveContains(token)
    }
}
