import Foundation

public enum AppIdentity {
    public static let name = "alfa_os"
    static let bundleID = "com.johannesleoberger.alfaos"
    public static let keychainPrefix = "\(bundleID)."
    public static let folder = name
    public static let stashFolder = "DIYStash"
    public static let stashStore = "DIYStash.store"
}
