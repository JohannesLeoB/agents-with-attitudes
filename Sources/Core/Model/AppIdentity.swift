import Foundation

public enum AppIdentity {
    public static let name = "alfa_os"
    static let bundleID = identity(Bundle.main.bundleIdentifier)

    static func identity(_ running: String?) -> String {
        let base = "com.johannesleoberger.alfaos"
        guard let running, running.hasPrefix(base + ".") else { return base }
        return running
    }
    public static let keychainPrefix = "\(bundleID)."
    public static let isProbe = bundleID.hasSuffix(".probe")
    public static let folder = isProbe ? name + " Probe" : name
    public static let stashFolder = isProbe ? "DIYStash Probe" : "DIYStash"
}
