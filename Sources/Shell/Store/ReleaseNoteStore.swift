import Foundation

public struct ReleaseNoteStore {
    private static let name = "release_notes"
    private static let seenKey = "shell.releaseNotes.seen"

    private let bundle: Bundle
    private let defaults: UserDefaults

    public init(bundle: Bundle = .main, defaults: UserDefaults = .standard) {
        self.bundle = bundle
        self.defaults = defaults
    }

    public func notes() -> [ReleaseNote] {
        guard let url = bundle.url(forResource: Self.name, withExtension: "json"), let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([ReleaseNote].self, from: data)) ?? []
    }

    public var build: Int {
        Int(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0
    }

    public var seen: Int {
        defaults.integer(forKey: Self.seenKey)
    }

    public func markSeen(_ build: Int) {
        defaults.set(build, forKey: Self.seenKey)
    }
}
