import AppKit
import Chrome
import Core
import Design
import Draws
import Observation
import SwiftUI

@MainActor
@Observable
final class BoardImages {
    private(set) var images: [String: NSImage] = [:]
    private(set) var missing: Set<String> = []
    @ObservationIgnored private var asked: Set<String> = []

    func image(_ path: String, from draws: DrawsState) -> NSImage? {
        if let image = images[path] { return image }
        guard !path.isEmpty, asked.insert(path).inserted else { return nil }
        Task {
            guard let data = await draws.load(path), let image = NSImage(data: data) else {
                missing.insert(path)
                return
            }
            images[path] = image
        }
        return nil
    }

    func preload(_ paths: [String], from draws: DrawsState) async {
        for path in Set(paths) where images[path] == nil && !path.isEmpty {
            guard let data = await draws.load(path), let image = NSImage(data: data) else {
                missing.insert(path)
                continue
            }
            images[path] = image
        }
    }

    func aspect(_ piece: BoardPiece, from draws: DrawsState) -> Double {
        guard let size = image(piece.path, from: draws)?.size, size.width > 0, size.height > 0 else { return Tokens.Ratio.pictureAspect }
        let aspect = size.height / size.width
        return piece.quarterTurned ? 1 / aspect : aspect
    }
}

struct BoardSheet: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let images: BoardImages
    let page: BoardPage?
    let selected: String?
    let company: String
    var hiding: String? = nil
    var printed = false

    private var setup: BoardSetup { draws.boardSetup }
    private var ink: Color { SheetDrawing.paper.color(\.sheetInk) }

    var body: some View {
        let values = draws.placeholders(for: page, company: company)
        ZStack(alignment: .topLeading) {
            SheetDrawing.paper.color(\.sheet)
            if !printed, let master = draws.editedMaster {
                masterBody(master)
            } else {
                pageBody(values)
            }
        }
        .frame(width: setup.width, height: setup.height)
        .clipped()
    }

    @ViewBuilder
    private func masterBody(_ master: Master) -> some View {
        let resolved = setup.resolved(master.id) ?? master
        let own = Set(master.fields.map(\.id))
        if let area = resolved.area {
            Rectangle()
                .strokeBorder(appearance.color(\.focus), style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.hairline), dash: [CGFloat(Tokens.Spacing.step4)]))
                .frame(width: area.width, height: area.height)
                .offset(x: area.x, y: area.y)
        }
        ForEach(resolved.fields) { field in
            MasterFieldText(field: field, text: draws.sample(field) { appearance.string("draws.board.field." + $0) }, ink: ink, setup: setup)
                .opacity(field.id == hiding ? 0 : own.contains(field.id) ? 1 : Tokens.Opacity.faint)
                .overlay(alignment: .topLeading) {
                    if field.id == selected {
                        Rectangle().strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.hairline))
                            .frame(width: field.width, height: BoardLayout.height(field))
                            .offset(x: field.x, y: field.y)
                    }
                }
        }
    }

    @ViewBuilder
    private func pageBody(_ values: [String: String]) -> some View {
        Group {
            if let page {
                ForEach(BoardLayout.placed(page, draws: draws, images: images), id: \.piece.id) { spot in
                    picture(spot.piece, in: spot.frame)
                    if spot.piece.id != hiding {
                        caption(spot.piece, box: spot.caption, leading: spot.leading)
                    }
                }
            }
            ForEach(draws.master(of: page)?.fields ?? []) { field in
                if field.id != hiding, let text = MasterText.fill(field.text, values) {
                    MasterFieldText(field: field, text: text, ink: ink, setup: setup)
                }
            }
        }
    }

    private func picture(_ piece: BoardPiece, in frame: CGRect) -> some View {
        Group {
            if let image = images.image(piece.path, from: draws) {
                let turned = piece.quarterTurned
                let natural = turned ? CGSize(width: image.size.height, height: image.size.width) : image.size
                let scale = max(frame.width / max(natural.width, 1), frame.height / max(natural.height, 1))
                let filled = CGSize(width: natural.width * scale, height: natural.height * scale)
                Image(nsImage: image)
                    .resizable()
                    .frame(width: turned ? filled.height : filled.width, height: turned ? filled.width : filled.height)
                    .scaleEffect(x: piece.mirrored ? -1 : 1, y: 1)
                    .rotationEffect(.degrees(Double(piece.turn)))
                    .offset(x: (UnitPoint.center.x - piece.cropX) * (filled.width - frame.width), y: (UnitPoint.center.y - piece.cropY) * (filled.height - frame.height))
            } else {
                Rectangle().fill(SheetDrawing.paper.color(\.sheetWell))
                    .overlay {
                        if images.missing.contains(piece.path) {
                            VStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                                Glyph(.alert)
                                Text(verbatim: appearance.format("draws.board.missing", (piece.path as NSString).lastPathComponent))
                                    .designText(\.sheetInkSecondary, Tokens.TextStyle.caption)
                                    .multilineTextAlignment(.center)
                            }
                            .foregroundStyle(SheetDrawing.paper.color(\.sheetInkSecondary))
                            .padding(CGFloat(Tokens.Spacing.step8))
                        }
                    }
            }
        }
        .frame(width: frame.width, height: frame.height)
        .clipped()
        .overlay {
            if piece.outline { Rectangle().strokeBorder(ink, lineWidth: CGFloat(Tokens.Size.hairline) / 2) }
        }
        .overlay {
            if piece.id == selected {
                Rectangle().strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.segmentStroke))
            }
        }
        .offset(x: frame.minX, y: frame.minY)
    }

    private func caption(_ piece: BoardPiece, box: CGRect, leading: Bool) -> some View {
        VStack(alignment: leading ? .leading : .trailing, spacing: 0) {
            ForEach(Array(piece.shownLines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).frame(height: setup.captionLine)
            }
        }
        .font(BoardType.font(setup.font("caption"), size: setup.captionSize))
        .foregroundStyle(ink)
        .frame(width: box.width, alignment: leading ? .leading : .trailing)
        .offset(x: box.minX, y: box.minY)
    }
}

struct MasterFieldText: View {
    let field: MasterField
    let text: String
    let ink: Color
    let setup: BoardSetup

    var body: some View {
        Text(verbatim: field.upper ? text.uppercased() : text)
            .font(Self.font(field, setup))
            .foregroundStyle(ink)
            .multilineTextAlignment(field.align == .trailing ? .trailing : field.align == .center ? .center : .leading)
            .lineLimit(field.role == .sign ? 1 : nil)
            .minimumScaleFactor(field.role == .sign ? Tokens.Scale.drawingMin : 1)
            .frame(width: field.width, alignment: field.align == .trailing ? .trailing : field.align == .center ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .offset(x: field.x, y: field.y)
    }

    static func font(_ field: MasterField, _ setup: BoardSetup) -> Font {
        BoardType.font(setup.font(field.role.rawValue), size: field.size)
    }
}

enum BoardType {
    static func font(_ face: BoardFont, size: Double) -> Font {
        let weight = Typeface.weight(face.weight)
        return switch face.family {
        case BoardFont.system: .system(size: size, weight: weight)
        case BoardFont.monospaced: .system(size: size, weight: weight, design: .monospaced)
        default: .custom(face.family, size: size).weight(weight)
        }
    }
}

enum BoardLayout {
    static func height(_ field: MasterField) -> Double {
        field.size * Tokens.LineHeight.title * Double(max(1, field.text.components(separatedBy: "\n").count))
    }

    struct Spot {
        let piece: BoardPiece
        let frame: CGRect
        let caption: CGRect
        let leading: Bool
    }

    @MainActor
    static func placed(_ page: BoardPage, draws: DrawsState, images: BoardImages) -> [Spot] {
        let geometry = draws.geometry(of: page)
        if !page.isCollage {
            return page.pieces.prefix(page.columns).enumerated().map { index, piece in
                let frame = geometry.fitted(geometry.tile(columns: page.columns, index: index), aspect: images.aspect(piece, from: draws))
                let caption = geometry.caption(for: frame, lines: piece.shownLines.count, place: .belowLeft)
                return Spot(piece: piece, frame: frame,
                            caption: CGRect(x: caption.minX, y: caption.minY, width: geometry.captionWidth(columns: page.columns), height: caption.height),
                            leading: true)
            }
        }
        let frames = page.pieces.map { (id: $0.id, frame: geometry.frame($0, aspect: images.aspect($0, from: draws))) }
        return page.pieces.sorted { $0.order < $1.order }.compactMap { piece in
            guard let frame = frames.first(where: { $0.id == piece.id })?.frame else { return nil }
            let others = frames.filter { $0.id != piece.id }.map(\.frame)
            let place = geometry.bestPlace(for: frame, lines: piece.shownLines.count, others: others)
            return Spot(piece: piece, frame: frame, caption: geometry.caption(for: frame, lines: piece.shownLines.count, place: place),
                        leading: place.leading)
        }
    }
}
