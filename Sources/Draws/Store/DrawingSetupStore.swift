import Foundation

public enum DrawingSetupStore {
    public static func load(_ url: URL?) -> DrawingSetup {
        guard let url, let data = try? Data(contentsOf: url), let setup = try? JSONDecoder().decode(DrawingSetup.self, from: data) else {
            return .empty
        }
        return setup
    }
}
