import Foundation

public enum ActivityEngine {
    static let detailMark = " \u{00B7} "
    static let valueMark = ": "

    public static func pieces(_ blocks: [TurnBlock]) -> [TurnPiece] {
        var pieces: [TurnPiece] = []
        for block in blocks {
            let activity: TurnActivity
            switch block {
            case .activity(let label, let failed, let seconds):
                activity = TurnActivity(label: label, state: failed ? .failed : .done, seconds: seconds)
            case .running(let label):
                activity = TurnActivity(label: label, state: .running, seconds: nil)
            default:
                pieces.append(.block(block))
                continue
            }
            if case .activities(let activities) = pieces.last {
                pieces[pieces.count - 1] = .activities(activities + [activity])
            } else {
                pieces.append(.activities([activity]))
            }
        }
        return pieces
    }

    public static func seconds(_ activities: [TurnActivity]) -> Double? {
        let known = activities.compactMap(\.seconds)
        return known.isEmpty ? nil : known.reduce(0, +)
    }

    public static func topics(_ activities: [TurnActivity]) -> [String] {
        var seen = Set<String>()
        return activities.filter { $0.state == .done }.map(topic).filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    static func split(_ label: String) -> (name: String, detail: String?) {
        guard let range = label.range(of: detailMark) else { return (label, nil) }
        let detail = String(label[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (String(label[..<range.lowerBound]), detail.isEmpty ? nil : detail)
    }

    static func topic(_ activity: TurnActivity) -> String {
        let label = activity.label
        if let range = label.range(of: detailMark) {
            return (String(label[range.upperBound...]) as NSString).lastPathComponent
        }
        if let range = label.range(of: valueMark) {
            return String(label[range.upperBound...])
        }
        return label.split(separator: " ").first.map(String.init) ?? label
    }
}
