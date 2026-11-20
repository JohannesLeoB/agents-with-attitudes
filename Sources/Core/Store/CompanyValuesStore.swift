import Foundation

public enum CompanyValuesStore {
    private static let values: [String: String] = load()

    public static func valueOrEmpty(_ key: String) -> String {
        values[key] ?? ""
    }

    private static func load() -> [String: String] {
        let url = AppFolders.support.appendingPathComponent("company.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        do {
            let data = try Data(contentsOf: url)
            guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
            return object.compactMapValues { $0 as? String }
        } catch {
            Log.failure("CompanyValuesUnreadable", detail: String(describing: error))
            return [:]
        }
    }
}
