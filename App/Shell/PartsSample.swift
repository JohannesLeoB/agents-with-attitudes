import Foundation

struct PartsSample: Decodable {
    struct Fact: Decodable {
        let label: String
        let value: String
    }

    struct Cell: Decodable {
        let id: String
        let label: String
        let value: String
        let wide: Bool
    }

    struct Iso: Decodable {
        let segments: String
        let scale: Double
        let stroke: Double
    }

    struct LibraryCabinet: Decodable {
        let name: String
        let art: String
        let code: String
        let width: Int
        let fronts: String
    }

    struct Library: Decodable {
        let segments: String
        let cabinets: [LibraryCabinet]
    }

    struct Slider: Decodable {
        let label: String
        let value: Double
        let low: Double
        let high: Double
        let step: Double
        let unit: String
    }

    struct Plan: Decodable {
        let widths: [Double]
        let labels: [String]
        let worktop: Double
        let cabinet: Double
        let plinth: Double
        let stroke: Double
        let fine: Double
        let chain: Double
        let textSize: Double
    }

    struct Paper: Decodable {
        let width: Double
        let height: Double
        let margin: Double
        let stroke: Double
        let labelSize: Double
        let textSize: Double
        let stampSize: Double
        let pad: Double
    }

    struct Window: Decodable {
        let width: Double
        let height: Double
    }

    let window: Window
    let area: String
    let count: String
    let smallCount: String
    let rows: [String]
    let letters: String
    let person: String
    let initials: String
    let subject: String
    let preview: String
    let time: String
    let badge: String
    let section: String
    let sectionDetail: String
    let projects: [String]
    let projectMeta: String
    let addLabel: String
    let fieldLabel: String
    let fieldSub: String
    let fieldValue: String
    let toggleLabel: String
    let choice: String
    let longLabel: String
    let statLabel: String
    let placeholder: String
    let query: String
    let secret: String
    let button: String
    let action: String
    let question: String
    let yes: String
    let hold: String
    let noticeTitle: String
    let noticeText: String
    let successTitle: String
    let warningTitle: String
    let placeholderTitle: String
    let placeholderText: String
    let toast: String
    let undo: String
    let selection: String
    let selectionOne: String
    let selectionActions: [String]
    let file: String
    let fileSize: String
    let address: String
    let stage: String
    let mention: String
    let working: String
    let priceFrom: String
    let priceNote: String
    let priceTo: String
    let priceStart: Double
    let priceShare: Double
    let connections: [String]
    let certainty: [String]
    let menuHead: String
    let menu: [String]
    let menuMeta: String
    let options: [String]
    let tree: [String]
    let board: [String]
    let facts: [Fact]
    let variant: String
    let variantMeta: String
    let glassMark: String
    let glassTitle: String
    let glassText: String
    let hero: String
    let heroSub: String
    let heroMark: String
    let segments: [String]
    let segmentWidth: Double
    let segmentHeight: Double
    let drawers: Int
    let plan: Plan
    let iso: Iso
    let library: Library
    let slider: Slider
    let swatches: [String]
    let titleCells: [Cell]
    let stamp: String
    let paper: Paper
    let rasterRows: Int

    static func load(_ bundle: Bundle = .main) throws -> PartsSample {
        guard let url = bundle.url(forResource: "parts_sheet", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(PartsSample.self, from: Data(contentsOf: url))
    }

    func row(_ index: Int) -> String { rows[index % rows.count] }

    func project(_ index: Int) -> String { projects[index % projects.count] }
}
