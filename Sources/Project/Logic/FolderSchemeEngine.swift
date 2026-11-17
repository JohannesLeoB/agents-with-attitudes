import Foundation

public struct SchemeLine: Identifiable, Equatable, Sendable {
    public let folder: SchemeFolder
    public let level: Int
    public let path: String

    public var id: String { folder.id }
}

public enum FolderSchemeEngine {
    public static let separator = "/"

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
            guard let path = scheme.path(for: role) else { return true }
            return !known.contains(path)
        }
    }

    public static func adding(_ folder: SchemeFolder, under parent: String?, to folders: [SchemeFolder]) -> [SchemeFolder] {
        guard let parent else { return folders + [folder] }
        return folders.map { item in
            var item = item
            if item.id == parent {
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
            if item.id == id { item.name = name }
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
            let moved = result.remove(at: index)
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
                let moved = item.children.remove(at: index)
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

    public static func components(_ path: String) -> [String] {
        path.components(separatedBy: separator).filter { !$0.isEmpty }
    }
}
