import Core
import Foundation

extension DrawsState {
    static let workExtension = "json"

    var draftFile: URL? {
        guard let draftFolder, !draftName.isEmpty else { return nil }
        return draftFolder.appending(path: draftName + "." + Self.workExtension)
    }

    /// Works in the app's store, the most recently changed first.
    @discardableResult
    func listWorks() -> [DraftWork] {
        guard let draftFolder,
              let files = try? FileManager.default.contentsOfDirectory(at: draftFolder, includingPropertiesForKeys: [.contentModificationDateKey])
        else { return [] }
        let found = files.filter { $0.pathExtension == Self.workExtension }.map { url in
            let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            let letters = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([Variant].self, from: $0) }?.map(\.letter) ?? []
            return DraftWork(id: url.deletingPathExtension().lastPathComponent, modified: modified, letters: letters)
        }
        return found.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    public func refreshWorks() {
        works = listWorks()
    }

    /// Opens a kept work for editing; work without a project always lives in one of these.
    public func openWork(_ id: String) {
        guard projectID != nil || id != draftName else { return }
        draftName = id
        if projectID != nil { choose(project: nil) } else { load() }
        refreshWorks()
    }

    public func newWork() {
        draftName = freshWorkName()
        if projectID != nil { choose(project: nil) } else { load() }
        keepWorkNow()
    }

    public func renameWork(_ id: String, to name: String) {
        let clean = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let draftFolder, !clean.isEmpty, clean != id, !works.contains(where: { $0.id == clean }) else { return }
        let from = draftFolder.appending(path: id + "." + Self.workExtension)
        let to = draftFolder.appending(path: clean + "." + Self.workExtension)
        guard (try? FileManager.default.moveItem(at: from, to: to)) != nil else { return }
        if draftName == id { draftName = clean }
        refreshWorks()
    }

    /// Moves a work to the trash, from where it can be put back.
    public func trashWork(_ id: String) {
        guard let draftFolder else { return }
        try? FileManager.default.trashItem(at: draftFolder.appending(path: id + "." + Self.workExtension), resultingItemURL: nil)
        if draftName == id {
            draftName = ""
            if projectID == nil { load() }
        }
        refreshWorks()
    }

    public func fileURL(of work: String) -> URL? {
        draftFolder?.appending(path: work + "." + Self.workExtension)
    }

    func freshWorkName() -> String {
        let base = Date().formatted(.dateTime.year().month(.twoDigits).day(.twoDigits).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
            .locale(Format.locale(of: .main)))
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: ".")
        let taken = Set(listWorks().map(\.id))
        var name = base
        var number = 2
        while taken.contains(name) {
            name = base + " " + String(number)
            number += 1
        }
        return name
    }

    private func keepWorkNow() {
        guard let draftFile, let data = try? JSONEncoder().encode(variants) else { return }
        try? FileManager.default.createDirectory(at: draftFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: draftFile, options: .atomic)
        refreshWorks()
    }
}
