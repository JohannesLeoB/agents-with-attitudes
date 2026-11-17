import Foundation

public enum MediaEntry: Sendable {
    case file(MediaFile)
    case folder
    case missing
    case skipped
}

public struct MediaRoot: Sendable, Equatable {
    public let url: URL
    public let plain: String
    public let real: String

    public init(_ url: URL) {
        self.url = url
        plain = url.standardizedFileURL.path
        real = Self.canonical(url.path) ?? url.resolvingSymlinksInPath().standardizedFileURL.path
    }

    public static func canonical(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    public func relative(_ path: String) -> String? {
        for base in [real, plain] {
            if path == base { return "" }
            if path.hasPrefix(base + MediaListEngine.separator) { return String(path.dropFirst(base.count + 1)) }
        }
        return nil
    }

    public func url(of relative: String) -> URL {
        relative.isEmpty ? url : url.appendingPathComponent(relative)
    }

    public var watched: String { real }
}
