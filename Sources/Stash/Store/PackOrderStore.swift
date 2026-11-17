import Foundation

enum PackOrderStore {
    static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
    static let tail = 4
    static let attempts = 8

    static func folder(in root: URL) -> URL { root.appendingPathComponent("Auftraege", isDirectory: true) }

    static func makeID(at date: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let random = String((0..<tail).map { _ in alphabet.randomElement() ?? "0" })
        return "A-" + day + "-" + random
    }

    static func record(_ make: (String) -> PackOrder, in root: URL) -> PackOrder? {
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

    static func load(_ id: String, in root: URL) -> PackOrder? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: folder(in: root).appendingPathComponent(id + ".json")) else { return nil }
        return try? decoder.decode(PackOrder.self, from: data)
    }
}
