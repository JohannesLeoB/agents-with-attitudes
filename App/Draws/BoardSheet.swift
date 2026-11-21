import AppKit
import Chrome
import Core
import Design
import Draws
import Observation
import SwiftUI

/// Pictures of the moodboard, loaded once per path from the project folder or the disk.
@MainActor
@Observable
final class BoardImages {
    private(set) var images: [String: NSImage] = [:]
    @ObservationIgnored private var asked: Set<String> = []

    func image(_ path: String, from draws: DrawsState) -> NSImage? {
        if let image = images[path] { return image }
        guard !path.isEmpty, asked.insert(path).inserted else { return nil }
        Task {
            guard let data = await draws.load(path), let image = NSImage(data: data) else { return }
            images[path] = image
        }
        return nil
    }

    func aspect(_ piece: BoardPiece, from draws: DrawsState) -> Double {
        guard let size = image(piece.path, from: draws)?.size, size.width > 0, size.height > 0 else { return Tokens.Ratio.pictureAspect }
        let aspect = size.height / size.width
        return piece.quarterTurned ? 1 / aspect : aspect
    }
}

/// One printed moodboard page at its own size in points; nil page is the title page.
struct BoardSheet: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let images: BoardImages
    let page: BoardPage?
    let selected: String?
    let signature: String

    private var setup: BoardSetup { draws.setup.board }
    private var geometry: BoardGeometry { draws.boardGeometry }
    private var board: Board { draws.board }
    private var ink: Color { SheetDrawing.paper.color(\.sheetInk) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            SheetDrawing.paper.color(\.sheet)
            if let page {
                content(page)
            } else {
                cover
            }
        }
        .frame(width: setup.width, height: setup.height)
        .clipped()
    }

    private var dateText: String {
        (board.date ?? Date()).formatted(.dateTime.day().month(.wide).year().locale(Format.locale(of: .main)))
    }

    private func mark(_ text: String) -> Text {
        Text(verbatim: text).font(.system(size: setup.markSize, design: .monospaced))
    }

    private var cover: some View {
        ZStack(alignment: .topLeading) {
            heading(board.room, board.client, size: setup.titleSize)
            mark(dateText)
                .foregroundStyle(ink)
                .frame(width: setup.width - setup.margin * 2, alignment: .trailing)
                .offset(x: setup.margin, y: setup.margin)
            Text(verbatim: signature.uppercased())
                .font(.system(size: setup.signSize, weight: .bold, design: .monospaced))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(Tokens.Scale.drawingMin)
                .frame(width: setup.width - setup.margin * 2, height: setup.height - setup.margin * 2, alignment: .bottomTrailing)
                .offset(x: setup.margin, y: setup.margin)
        }
    }

    private func heading(_ first: String, _ second: String, size: Double) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: first)
            Text(verbatim: second)
        }
        .font(.system(size: size, weight: .medium))
        .foregroundStyle(ink)
        .frame(width: setup.width - setup.margin * 2, alignment: .topLeading)
        .offset(x: setup.margin, y: setup.margin)
    }

    private func content(_ page: BoardPage) -> some View {
        ZStack(alignment: .topLeading) {
            heading(page.heading, page.topic, size: setup.headSize)
            mark(String(draws.pageNumber(page.id)))
                .foregroundStyle(ink)
                .frame(width: setup.width - setup.margin * 2, alignment: .trailing)
                .offset(x: setup.margin, y: setup.margin)
            ForEach(BoardLayout.placed(page, draws: draws, images: images), id: \.piece.id) { spot in
                picture(spot.piece, in: spot.frame)
                caption(spot.piece, box: spot.caption, leading: spot.leading)
            }
            footer
        }
    }

    private var footer: some View {
        ZStack(alignment: .topLeading) {
            mark(board.footerCode)
            mark(dateText).offset(x: setup.footDate - setup.margin)
            mark(signature.uppercased()).frame(width: setup.width - setup.margin * 2, alignment: .trailing)
        }
        .foregroundStyle(ink)
        .frame(width: setup.width - setup.margin * 2, alignment: .leading)
        .offset(x: setup.margin, y: setup.height - setup.foot + (setup.foot - setup.markSize) / 2)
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
                    .offset(x: (0.5 - piece.cropX) * (filled.width - frame.width), y: (0.5 - piece.cropY) * (filled.height - frame.height))
            } else {
                Rectangle().fill(SheetDrawing.paper.color(\.sheetWell))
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
        .font(.system(size: setup.captionSize, design: .monospaced))
        .foregroundStyle(ink)
        .frame(width: box.width, alignment: leading ? .leading : .trailing)
        .offset(x: box.minX, y: box.minY)
    }
}

/// Frames of the pieces on a page: grid tiles or the collage as placed.
enum BoardLayout {
    struct Spot {
        let piece: BoardPiece
        let frame: CGRect
        let caption: CGRect
        let leading: Bool
    }

    @MainActor
    static func placed(_ page: BoardPage, draws: DrawsState, images: BoardImages) -> [Spot] {
        let geometry = draws.boardGeometry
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
