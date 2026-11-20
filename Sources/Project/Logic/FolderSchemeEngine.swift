import Foundation

public struct SchemeLine: Identifiable, Equatable, Sendable {
    public let folder: SchemeFolder
    public let level: Int
    public let path: String

    public var id: String { folder.id }
}

public enum FolderSchemeEngine {
    public static let separator = "/"
    static let unsafe = CharacterSet(charactersIn: "/:")

    public static func safeName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: unsafe).joined(separator: "-")
    }

    public static func unique(_ stem: String, extension ext: String = "", taken: (String) -> Bool) -> String {
        func named(_ index: Int?) -> String {
            stem + (index.map { " " + String($0) } ?? "") + (ext.isEmpty ? "" : "." + ext)
        }
        guard taken(named(nil)) else { return named(nil) }
        var index = 2
        while taken(named(index)) { index += 1 }
        return named(index)
    }

    public static func lines(_ folders: [SchemeFolder], level: Int = 0, prefix: String = "") -> [SchemeLine] {
        folders.flatMap { folder -> [SchemeLine] in
            let path = prefix.isEmpty ? folder.name : prefix + separator + folder.name
            return [SchemeLine(folder: folder, level: level, path: path)]
                + lines(folder.children, level: level + 1, prefix: path)
        }
    }

    public static func paths(_ folders: [SchemeFolder]) -> [String] {
        lines(folders).map(\.path)
    }

    public static func path(of id: String, in folders: [SchemeFolder]) -> String? {
        lines(folders).first { $0.folder.id == id }?.path
    }

    public static func dangling(_ scheme: FolderScheme) -> [ProjectRole] {
        let known = Set(paths(scheme.folders))
        return ProjectRole.allCases.filter { role in
            guard let path = scheme.path(for: role) else { return false }
            return !known.contains(path)
        }
    }

    public static func unique(_ name: String, among siblings: [SchemeFolder]) -> String {
        let taken = Set(siblings.map(\.name))
        return unique(name, taken: taken.contains)
    }

    public static func adding(_ folder: SchemeFolder, under parent: String?, to folders: [SchemeFolder]) -> [SchemeFolder] {
        var folder = folder
        guard let parent else {
            folder.name = unique(folder.name, among: folders)
            return folders + [folder]
        }
        return folders.map { item in
            var item = item
            if item.id == parent {
                folder.name = unique(folder.name, among: item.children)
                item.children.append(folder)
            } else {
                item.children = adding(folder, under: parent, to: item.children)
            }
            return item
        }
    }

    public static func renaming(_ id: String, to name: String, in folders: [SchemeFolder]) -> [SchemeFolder] {
        folders.map { item in
            var item = item
            if item.id == id { item.name = unique(name, among: folders.filter { $0.id != id }) }
            item.children = renaming(id, to: name, in: item.children)
            return item
        }
    }

    public static func removing(_ id: String, from folders: [SchemeFolder]) -> [SchemeFolder] {
        folders.filter { $0.id != id }.map { item in
            var item = item
            item.children = removing(id, from: item.children)
            return item
        }
    }

    public static func indenting(_ id: String, in folders: [SchemeFolder]) -> [SchemeFolder] {
        if let index = folders.firstIndex(where: { $0.id == id }) {
            guard index > 0 else { return folders }
            var result = folders
            var moved = result.remove(at: index)
            moved.name = unique(moved.name, among: result[index - 1].children)
            result[index - 1].children.append(moved)
            return result
        }
        return folders.map { item in
            var item = item
            item.children = indenting(id, in: item.children)
            return item
        }
    }

    public static func outdenting(_ id: String, in folders: [SchemeFolder]) -> [SchemeFolder] {
        var result: [SchemeFolder] = []
        for item in folders {
            var item = item
            if let index = item.children.firstIndex(where: { $0.id == id }) {
                var moved = item.children.remove(at: index)
                moved.name = unique(moved.name, among: folders)
                result.append(item)
                result.append(moved)
            } else {
                item.children = outdenting(id, in: item.children)
                result.append(item)
            }
        }
        return result
    }

    public static func following(_ roles: [String: String], from old: String, to new: String) -> [String: String] {
        roles.mapValues { path in
            if path == old { return new }
            if path.hasPrefix(old + separator) { return new + path.dropFirst(old.count) }
            return path
        }
    }
}
