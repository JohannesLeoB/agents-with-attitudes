import Chrome
import Core
import Draws
import Foundation
import Project
import Shell
import Stash
import UniformTypeIdentifiers

@MainActor
enum ApplianceList {
    static func target(projects: ProjectsState, draws: DrawsState, company: @escaping @MainActor () -> String) -> CheckoutTarget {
        CheckoutTarget(id: "projects.appliances", label: {
            let texts = Texts()
            return texts.format("projects.checkout.appliances", project(projects, draws)?.name ?? texts.string("projects.checkout.saveAs"))
        }) { pieces in
            await write(pieces, into: project(projects, draws), projects: projects, company: company())
        }
    }

    private static func project(_ projects: ProjectsState, _ draws: DrawsState) -> (id: String, name: String)? {
        (projects.selected ?? draws.project).map { ($0.id, $0.name) }
    }

    private static func write(_ pieces: [CheckoutPiece], into project: (id: String, name: String)?, projects: ProjectsState, company: String) async -> CheckoutResult {
        let texts = Texts()
        let columns = [
            SheetColumn(texts.string("projects.appliances.position"), right: true),
            SheetColumn(texts.string("stash.role.makerNumber")),
            SheetColumn(texts.string("stash.role.title"), flexible: true),
            SheetColumn(texts.string("stash.role.maker")),
            SheetColumn(texts.string("stash.role.group")),
            SheetColumn(texts.string("projects.appliances.quantity"), right: true),
        ]
        let rows = pieces.enumerated().map { index, piece in
            [Format.number(index + 1)] + [SourceRole.makerNumber, .title, .maker, .group].map { piece.roles[$0.rawValue] ?? "" }
                + [piece.quantity.map(Format.number) ?? ""]
        }
        let title = texts.string("projects.appliances.title")
        let day = Date.now.formatted(.dateTime.day().month(.wide).year().locale(texts.locale))
        let subline = Format.join([project?.name ?? "", day, texts.count("projects.appliances.lines", rows.count)])
        let pdf = ItemExportEngine.table(rows, columns: columns, heading: [company, title, subline]) { page, pages in
            texts.format("stash.export.page", Format.number(page), Format.number(pages))
        }
        guard let pdf else { return CheckoutResult(taken: 0, failure: StashError("stash.export.unrendered")) }
        let csv = CSV.serialize(header: columns.map(\.title), rows: rows)
        let name = Format.join([title, project?.name ?? "", Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())], separator: " ")
        do {
            let made: [URL]
            if let project {
                made = [try await projects.place(pdf, named: name + ".pdf", as: .trades, into: project.id),
                        try await projects.place(csv, named: name + ".csv", as: .trades, into: project.id)]
            } else {
                guard let file = SaveFlow.target(name: name + ".pdf", types: [.pdf]) else { return CheckoutResult(taken: 0) }
                let sheet = file.deletingPathExtension().appendingPathExtension("csv")
                try pdf.write(to: file, options: .atomic)
                try csv.write(to: sheet, options: .atomic)
                made = [file, sheet]
            }
            return CheckoutResult(taken: pieces.count, made: made) {
                made.forEach { try? FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
            }
        } catch {
            return CheckoutResult(taken: 0, failure: error)
        }
    }
}
