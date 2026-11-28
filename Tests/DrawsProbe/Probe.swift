import XCTest
import Foundation
@testable import Draws

final class Probe: XCTestCase {
    func testDump() throws {
        let setup = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/draws_setup.json")
        let packs = DrawingSetupStore.packs(setup)
        let library = PlanEngine.packLibrary(packs.kitchen)
        let work = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/alfa_os/Draws/Arbeiten/22.11.2026, 01.09.json")
        let variants = try JSONDecoder().decode([Variant].self, from: Data(contentsOf: work))
        func r(_ v: Double) -> String { let x = (v * 1000).rounded() / 1000; return x == x.rounded() ? String(Int(x)) : String(x) }
        var lines: [String] = []
        for variant in variants {
            for (index, zone) in variant.zones.enumerated() {
                guard let pack = packs.kitchen, let spec = PlanEngine.kitchen(zone, library: library, prefix: PlanEngine.prefix(index), pack: pack) else { continue }
                guard let built = try? Kitchen.generate(spec, pack: pack) else { lines.append("\(variant.letter) zone \(index) error"); continue }
                for p in built.parts {
                    lines.append([variant.letter, p.id, p.material, p.role ?? "", r(p.x), r(p.y), r(p.z), r(p.w), r(p.d), r(p.h)].joined(separator: " "))
                }
            }
        }
        try lines.joined(separator: "\n").appending("\n").write(toFile: ProcessInfo.processInfo.environment["PROBE_OUT"] ?? "/dev/null", atomically: true, encoding: .utf8)
    }
}

final class ProbeLines: XCTestCase {
    func testLines() throws {
        let setupURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/draws_setup.json")
        let packs = DrawingSetupStore.packs(setupURL)
        let setup = DrawingSetupStore.load(setupURL)
        let library = PlanEngine.packLibrary(packs.kitchen)
        let work = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/alfa_os/Draws/Arbeiten/22.11.2026, 01.09.json")
        let variants = try JSONDecoder().decode([Variant].self, from: Data(contentsOf: work))
        var lines: [String] = []
        let f = { (v: CGFloat) in String(format: "%.2f", Double(v)) }
        for variant in variants {
            let rows = PlanEngine.drawnZones(variant).count
            let size = PlanEngine.rowSize(setup.sheet, rows: rows)
            let scale = PlanEngine.scale(variant, setup: setup, packs: packs, library: library)
            let limit = size.width * (packs.layout(nil)?.cells.first?.width ?? 1)
            for (index, zone) in variant.zones.enumerated() {
                guard let sheet = try? PlanEngine.drawing(zone, setup: setup, packs: packs, library: library, prefix: PlanEngine.prefix(index),
                                                          size: size, scale: scale.map(Double.init), look: ViewSpec(kind: .iso), style: nil,
                                                          dimensions: true, fonts: SheetFonts(sans: "x")) else { continue }
                for item in sheet.items {
                    switch item {
                    case let .line(a, b, width, _) where max(a.x, b.x) <= limit:
                        lines.append([variant.letter, String(index), f(a.x), f(a.y), f(b.x), f(b.y), String(width)].joined(separator: " "))
                    case let .text(text, at, _, _, _, _, _) where at.x <= limit:
                        lines.append([variant.letter, String(index), "T", text, f(at.x), f(at.y)].joined(separator: " "))
                    default: break
                    }
                }
            }
        }
        try lines.joined(separator: "\n").appending("\n").write(toFile: ProcessInfo.processInfo.environment["PROBE_LINES"] ?? "/dev/null", atomically: true, encoding: .utf8)
    }
}
