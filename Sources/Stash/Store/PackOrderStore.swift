import Foundation

public enum PackOrderStore {
    public static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
    public static let tail = 4
    public static let attempts = 8

    public static func folder(in root: URL) -> URL { root.appendingPathComponent("Auftraege", isDirectory: true) }

    public static func makeID(at date: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let random = String((0..<tail).map { _ in alphabet.randomElement() ?? "0" })
        return "A-" + day + "-" + random
    }

    public static func record(_ make: (String) -> PackOrder, in root: URL) -> PackOrder? {
        let folder = folder(in: root)
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        for _ in 0..<attempts {
            let order = make(makeID())
            guard let data = try? encoder.encode(order) else { return nil }
            let file = folder.appendingPathComponent(order.order + ".json")
            if (try? data.write(to: file, options: .withoutOverwriting)) != nil { return order }
        }
        return nil
    }
}
