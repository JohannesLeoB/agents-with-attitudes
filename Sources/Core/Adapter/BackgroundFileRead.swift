import Foundation

public enum BackgroundFileRead {
    public static func data(at url: URL) async -> Data? {
        await Task.detached { try? Data(contentsOf: url) }.value
    }
}
