import Core
import Foundation
import SwiftData

public struct LineAvailability: Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let assemblyPosition: Int
    public let state: LineState
    public let needed: Int
    public let free: Int
    public let shortage: Int
}

@MainActor
public enum ProjectEngine {
    public static func lines(of project: Project, in all: [ProjectLine]) -> [ProjectLine] {
        all.filter { $0.projectUID == project.uid }.sorted { ($0.assemblyPosition, $0.position) < ($1.assemblyPosition, $1.position) }
    }

    public static func reserved(position: Int, in all: [ProjectLine]) -> Int {
        all.filter { $0.position == position && $0.state == .reserved }.reduce(0) { $0 + $1.qty }
    }

    public static func free(_ item: Item, in all: [ProjectLine]) -> Int {
        item.quantity - reserved(position: item.position, in: all)
    }

    @discardableResult
    public static func addItem(to project: Project, position: Int, qty: Int, assembly: Int = 0, lines all: [ProjectLine],
                        context: ModelContext) throws -> ProjectLine {
        guard qty > 0 else { throw StashError("stash.error.countBelowOne") }
        if let line = all.first(where: { $0.projectUID == project.uid && $0.position == position && $0.assemblyPosition == assembly && $0.state == .need }) {
            line.qty += qty
            return line
        }
        let line = ProjectLine(projectUID: project.uid, position: position, qty: qty, assemblyPosition: assembly)
        context.insert(line)
        return line
    }

    public static func addAssembly(to project: Project, parent: Item, count: Int, bom: [BomLine], items: [Item], lines all: [ProjectLine],
                            context: ModelContext) throws {
        guard count > 0 else { throw StashError("stash.error.countBelowOne") }
        let parts = bom.filter { $0.parentPosition == parent.position }
        guard !parts.isEmpty else { throw StashError("stash.error.noBom", String(parent.position)) }
        for part in parts {
            guard part.qty > 0, items.contains(where: { $0.position == part.childPosition }) else {
                throw StashError("stash.error.bomPartGone", String(part.childPosition))
            }
        }
        var pending = all
        for part in parts {
            let line = try addItem(to: project, position: part.childPosition, qty: part.qty * count, assembly: parent.position,
                                   lines: pending, context: context)
            if !pending.contains(where: { $0 === line }) { pending.append(line) }
        }
    }

    public static func removeLine(_ line: ProjectLine, context: ModelContext) throws {
        guard line.state != .consumed else { throw StashError("stash.error.lineConsumed") }
        context.delete(line)
    }

    public static func availability(of project: Project, items: [Item], lines all: [ProjectLine]) -> [LineAvailability] {
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        return lines(of: project, in: all).map { line in
            let item = byPosition[line.position]
            let available = item.map { Self.free($0, in: all) } ?? 0
            let shortage: Int
            switch line.state {
            case .need: shortage = max(0, line.qty - available)
            case .reserved: shortage = max(0, line.qty - (item?.quantity ?? 0))
            case .consumed: shortage = 0
            }
            return LineAvailability(position: line.position, name: item?.name ?? "", unit: item?.unit ?? "",
                                    assemblyPosition: line.assemblyPosition, state: line.state, needed: line.qty, free: available, shortage: shortage)
        }
    }

    public static func shortages(items: [Item], projects: [Project], lines all: [ProjectLine]) -> [Int: Int] {
        var result: [Int: Int] = [:]
        for project in projects where project.status != .done {
            for entry in availability(of: project, items: items, lines: all) where entry.shortage > 0 {
                result[entry.position, default: 0] += entry.shortage
            }
        }
        return result
    }

    public static func reserve(_ project: Project, items: [Item], lines all: [ProjectLine]) throws {
        let mine = lines(of: project, in: all).filter { $0.state == .need }
        guard !mine.isEmpty else { throw StashError("stash.error.noNeed") }
        var running: [Int: Int] = [:]
        var missing: [String] = []
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        for line in mine {
            guard let item = byPosition[line.position] else { throw StashError("stash.error.positionGone", String(line.position)) }
            try StockEngine.check(item)
            let available = free(item, in: all) - running[line.position, default: 0]
            if line.qty > available { missing.append(Format.join(["#" + String(item.position), item.name, String(line.qty - max(0, available)), item.unit], separator: " ")) }
            running[line.position, default: 0] += line.qty
        }
        guard missing.isEmpty else { throw StashError("stash.error.reserveShort", missing.joined(separator: "; ")) }
        for line in mine { line.state = .reserved }
    }

    public static func release(_ project: Project, lines all: [ProjectLine]) {
        for line in lines(of: project, in: all) where line.state == .reserved { line.state = .need }
    }

    public static func consume(_ project: Project, items: [Item], lines all: [ProjectLine], context: ModelContext) throws {
        let open = lines(of: project, in: all).filter { $0.state != .consumed }
        guard !open.isEmpty else { throw StashError("stash.error.nothingToConsume") }
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var totals: [Int: Int] = [:]
        for line in open { totals[line.position, default: 0] += line.qty }
        for (position, total) in totals {
            guard let item = byPosition[position] else { throw StashError("stash.error.positionGone", String(position)) }
            try StockEngine.check(item)
            let othersReserved = all.filter { $0.position == position && $0.state == .reserved && $0.projectUID != project.uid }.reduce(0) { $0 + $1.qty }
            guard item.quantity - othersReserved >= total else {
                throw StashError("stash.error.consumeShort", String(position), item.name, String(total - (item.quantity - othersReserved)), item.unit)
            }
        }
        try context.change {
            for (position, total) in totals.sorted(by: { $0.key < $1.key }) {
                try StockEngine.apply(byPosition[position]!, delta: -total, reason: .project, text: project.title(unnamed: ""), context: context)
            }
            for line in open { line.state = .consumed; line.consumedDate = Date() }
        }
    }

    public static func revert(_ project: Project, items: [Item], lines all: [ProjectLine], context: ModelContext) throws {
        let done = lines(of: project, in: all).filter { $0.state == .consumed }
        guard !done.isEmpty else { throw StashError("stash.error.nothingConsumed") }
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var totals: [Int: Int] = [:]
        for line in done { totals[line.position, default: 0] += line.qty }
        for position in totals.keys {
            guard let item = byPosition[position] else { throw StashError("stash.error.positionGone", String(position)) }
            try StockEngine.check(item)
        }
        try context.change {
            for (position, total) in totals.sorted(by: { $0.key < $1.key }) {
                try StockEngine.apply(byPosition[position]!, delta: total, reason: .project, text: StashText.string("stash.history.projectReturn", project.title(unnamed: "")), context: context)
            }
            for line in done { line.state = .need; line.consumedDate = nil }
        }
    }

    public static var header: [String] {
        ["position", "name", "quantity", "unit", "assembly", "status", "shortage"].map { StashText.string("stash.export.column." + $0) }
    }

    public static func fileContent(_ project: Project, items: [Item], lines all: [ProjectLine], state: (LineState) -> String) -> String {
        CSV.text(header: header, rows: availability(of: project, items: items, lines: all).map { entry in
            [String(entry.position), entry.name, String(entry.needed), entry.unit,
             entry.assemblyPosition == 0 ? "" : String(entry.assemblyPosition), state(entry.state), String(entry.shortage)]
        })
    }
}
