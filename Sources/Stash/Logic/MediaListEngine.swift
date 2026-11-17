import Foundation

public enum MediaListEngine {
    public static let separator = "/"

    public static func listing(_ files: [MediaFile], query: MediaQuery, fields: [String: MediaFields], withFolders: Bool) -> MediaListing {
        var kinds: [MediaKind: Int] = [:]
        var bytes = 0
        var cloud = 0
        for file in files where query.folder.map({ inside(file.folder, $0) }) ?? true {
            kinds[file.kind, default: 0] += 1
            bytes += file.size ?? 0
            if file.cloud { cloud += 1 }
        }
        return MediaListing(shown: shown(files, query: query, fields: fields), folders: withFolders ? folders(files) : nil, kinds: kinds,
                            total: files.count, bytes: bytes, cloud: cloud)
    }

    public static func shown(_ files: [MediaFile], query: MediaQuery, fields: [String: MediaFields]) -> [MediaFile] {
        let tokens = query.text.split(whereSeparator: \.isWhitespace).map(String.init)
        let found = files.filter { file in
            if !query.kinds.isEmpty, !query.kinds.contains(file.kind) { return false }
            if let folder = query.folder, !inside(file.folder, folder) { return false }
            return tokens.allSatisfy { token in
                file.name.localizedCaseInsensitiveContains(token) || file.folder.localizedCaseInsensitiveContains(token)
                    || (fields[file.id]?.matches(token) ?? false)
            }
        }
        return sorted(found, by: query.sort)
    }

    public static func sorted(_ files: [MediaFile], by sort: MediaSort) -> [MediaFile] {
        switch sort {
        case .name: files.sorted(by: byName)
        case .modified: files.sorted { newer($0.modified, $1.modified, $0, $1) }
        case .created: files.sorted { newer($0.created, $1.created, $0, $1) }
        case .captured: files.sorted { newer($0.facts?.captured, $1.facts?.captured, $0, $1) }
        case .size:
            files.sorted { left, right in
                let a = left.size ?? -1
                let b = right.size ?? -1
                return a == b ? byName(left, right) : a > b
            }
        }
    }

    public static func inside(_ folder: String, _ parent: String) -> Bool {
        parent.isEmpty || folder == parent || folder.hasPrefix(parent + separator)
    }

    public static func folders(_ files: [MediaFile]) -> [MediaFolderLine] {
        var counts: [String: Int] = [:]
        for file in files where !file.folder.isEmpty {
            var path = ""
            for part in file.folder.split(separator: Character(separator)) {
                path = path.isEmpty ? String(part) : path + separator + part
                counts[path, default: 0] += 1
            }
        }
        let paths = counts.keys.sorted(by: pathOrder)
        let parents = Set(paths.compactMap(parent))
        return paths.map { path in
            let parts = path.split(separator: Character(separator))
            return MediaFolderLine(path: path, name: String(parts.last ?? ""), level: parts.count - 1, count: counts[path] ?? 0,
                                   parent: parent(of: path), hasChildren: parents.contains(path))
        }
    }

    public static func parent(of path: String) -> String? {
        guard let cut = path.range(of: separator, options: .backwards) else { return nil }
        return String(path[..<cut.lowerBound])
    }

    public static func ancestors(of path: String) -> [String] {
        var found: [String] = []
        var next = parent(of: path)
        while let current = next {
            found.append(current)
            next = parent(of: current)
        }
        return found
    }

    public static func pathOrder(_ left: String, _ right: String) -> Bool {
        let a = left.split(separator: Character(separator))
        let b = right.split(separator: Character(separator))
        for (x, y) in zip(a, b) where x != y {
            return x.localizedStandardCompare(y) == .orderedAscending
        }
        return a.count < b.count
    }

    public static func byName(_ left: MediaFile, _ right: MediaFile) -> Bool {
        let order = left.name.localizedStandardCompare(right.name)
        return order == .orderedSame ? left.id < right.id : order == .orderedAscending
    }

    public static func newer(_ a: Date?, _ b: Date?, _ left: MediaFile, _ right: MediaFile) -> Bool {
        switch (a, b) {
        case let (a?, b?): a == b ? byName(left, right) : a > b
        case (.some, nil): true
        case (nil, .some): false
        case (nil, nil): byName(left, right)
        }
    }
}
