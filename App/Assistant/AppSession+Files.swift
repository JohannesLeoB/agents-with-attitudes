import AppKit
import Assistant
import Chrome
import Foundation
import Project
import UniformTypeIdentifiers

enum FileHandover: Equatable {
    case idle
    case done
    case failed(String)
}

extension AppSession {
    var conversationFiles: [AnswerFile] {
        EvidenceEngine.files(conversation.turns)
    }

    func stepPreview(_ offset: Int) {
        let files = conversationFiles
        guard !files.isEmpty else { return }
        let index = conversation.preview.flatMap { current in files.firstIndex { $0.id == current.id } }
        let next = index.map { ($0 + offset + files.count) % files.count } ?? (offset < 0 ? files.count - 1 : 0)
        preview(files[next])
    }

    func locate(_ file: AnswerFile) {
        conversation.preview = file
        if desk.currentID == Assembly.assistantArea { desk.unfold(.trailing) }
    }

    func openConversationFiles() {
        if conversation.preview == nil, let latest = conversationFiles.last {
            preview(latest)
        } else {
            desk.unfold(.trailing)
        }
    }

    func saveAnswer(_ file: AnswerFile) -> FileHandover {
        guard let source = answerURL(file) else { return .failed(Appearance(dark: false, still: true).string("shell.answerFile.missing")) }
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        if let type = UTType(filenameExtension: source.pathExtension) { panel.allowedContentTypes = [type] }
        panel.allowsOtherFileTypes = true
        panel.isExtensionHidden = false
        panel.canSelectHiddenExtension = true
        panel.nameFieldStringValue = file.name
        guard panel.runModal() == .OK, let target = panel.url else { return .idle }
        do {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: source, to: target)
            return .done
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func fileAnswer(_ file: AnswerFile, into chosen: String? = nil) async -> FileHandover {
        let texts = Appearance(dark: false, still: true)
        guard let project = chosen ?? answerProject else { return .failed(texts.string("shell.answerFile.noProject")) }
        guard let source = answerURL(file) else { return .failed(texts.string("shell.answerFile.missing")) }
        do {
            _ = try await assembly.projects.place(source, as: .inbox, into: project)
            return .done
        } catch let failure as ProjectFailure {
            return .failed(texts.string(failure.key))
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func mailAnswer(_ file: AnswerFile) -> FileHandover {
        guard let source = answerURL(file) else { return .failed(Appearance(dark: false, still: true).string("shell.answerFile.missing")) }
        return draftMail(subject: FileName.stem(file.name), body: "", file: source) ? .done
            : .failed(Appearance(dark: false, still: true).string("shell.answerFile.noMailbox"))
    }
}
