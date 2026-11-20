import AppKit
import Assistant
import Chrome
import Core
import Foundation
import Project
import UniformTypeIdentifiers

enum FileHandover: Equatable {
    case idle
    case done
    case failed(key: String, detail: String?)
}

extension AppSession {
    var conversationFiles: [AnswerFile] {
        EvidenceEngine.files(chat.turns)
    }

    func stepPreview(_ offset: Int) {
        let files = conversationFiles
        guard !files.isEmpty else { return }
        let index = chat.preview.flatMap { current in files.firstIndex { $0.id == current.id } }
        let next = index.map { ($0 + offset + files.count) % files.count } ?? (offset < 0 ? files.count - 1 : 0)
        preview(files[next])
    }

    func locate(_ file: AnswerFile) {
        chat.preview = file
        if desk.currentID == Assembly.assistantArea { desk.unfold(.trailing) }
    }

    func openConversationFiles() {
        if chat.preview == nil, let latest = conversationFiles.last {
            preview(latest)
        } else {
            desk.unfold(.trailing)
        }
    }

    func saveAnswer(_ file: AnswerFile) -> FileHandover {
        guard let source = answerURL(file) else { return .failed(key: "shell.answerFile.missing", detail: nil) }
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        if let type = UTType(filenameExtension: source.pathExtension) { panel.allowedContentTypes = [type] }
        panel.allowsOtherFileTypes = true
        panel.isExtensionHidden = false
        panel.canSelectHiddenExtension = true
        panel.nameFieldStringValue = file.name
        guard panel.runModal() == .OK, let target = panel.url else { return .idle }
        if let held = Self.identity(source), let chosen = Self.identity(target), held.isEqual(chosen) { return .done }
        do {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: source, to: target)
            return .done
        } catch {
            return .failed(key: "shell.answerFile.failed", detail: error.localizedDescription)
        }
    }

    private static func identity(_ url: URL) -> (any NSObjectProtocol)? {
        (try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.fileResourceIdentifierKey]))?.fileResourceIdentifier
    }

    func fileAnswer(_ file: AnswerFile, into chosen: String? = nil) async -> FileHandover {
        guard let project = chosen ?? answerProject else { return .failed(key: "shell.answerFile.noProject", detail: nil) }
        guard let source = answerURL(file) else { return .failed(key: "shell.answerFile.missing", detail: nil) }
        do {
            _ = try await assembly.projects.place(source, as: .inbox, into: project)
            return .done
        } catch let failure as ProjectFailure {
            return .failed(key: failure.key, detail: nil)
        } catch {
            return .failed(key: "shell.answerFile.failed", detail: error.localizedDescription)
        }
    }

    func mailAnswer(_ file: AnswerFile) -> FileHandover {
        guard let source = answerURL(file) else { return .failed(key: "shell.answerFile.missing", detail: nil) }
        switch draftMail(subject: FileName.stem(file.name), body: "", file: source) {
        case .drafted: return .done
        case .unreadable: return .failed(key: "shell.answerFile.unreadable", detail: nil)
        case .noAccount: return .failed(key: "shell.answerFile.noMailAccount", detail: nil)
        }
    }

    func saveHandout(_ handout: Handout) -> HandoutSave {
        HandoutStore(folder: EarthFolderStore.room(HandoutStore.room)).save(handout)
    }
}
