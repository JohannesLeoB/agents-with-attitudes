import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

/// The moodboard page on the desk: select, move, resize and crop pictures, drop files onto it.
struct BoardCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let images: BoardImages
    let signature: String
    @State private var grip: Grip?
    @State private var dropping = false
    @FocusState private var focused: Bool

    private enum Grip {
        case move(id: String, x: Double, y: Double)
        case size(id: String, width: Double, height: Double?)
        case crop(id: String, x: Double, y: Double)
    }

    var body: some View {
        let setup = draws.setup.board
        DotCanvas {
            GeometryReader { space in
                let inset = CGFloat(Tokens.Spacing.step32)
                let scale = max(Tokens.Scale.drawingMin, min((space.size.width - inset * 2) / setup.width, (space.size.height - inset * 2) / setup.height))
                let origin = CGPoint(x: (space.size.width - setup.width * scale) / 2, y: (space.size.height - setup.height * scale) / 2)
                ZStack(alignment: .topLeading) {
                    BoardSheet(draws: draws, images: images, page: draws.shownPage, selected: draws.selection, signature: signature)
                        .scaleEffect(scale, anchor: .topLeading)
                        .frame(width: setup.width * scale, height: setup.height * scale, alignment: .topLeading)
                        .shadowLayers(\.dragImage, shown: true)
                        .offset(x: origin.x, y: origin.y)
                        .allowsHitTesting(false)
                    if let spot = selectedSpot {
                        handle(spot.frame, scale: scale, origin: origin)
                    }
                    if draws.shownPage?.pieces.isEmpty ?? false {
                        ContentPlaceholder(kind: .empty, text: appearance.text("draws.board.hint"), glyph: { EmptyView() }, action: { EmptyView() })
                            .allowsHitTesting(false)
                    }
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(pointer(scale: scale, origin: origin))
                }
            }
        }
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.segmentStroke))
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
            Task { @MainActor in draws.addPictures(await Self.urls(providers)) }
            return true
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.delete) {
            guard let id = draws.selection, selectedSpot != nil else { return .ignored }
            draws.removePiece(id)
            return .handled
        }
        .onKeyPress(.escape) {
            guard draws.selection != nil else { return .ignored }
            draws.selection = nil
            return .handled
        }
    }

    private var spots: [BoardLayout.Spot] {
        draws.shownPage.map { BoardLayout.placed($0, draws: draws, images: images) } ?? []
    }

    private var selectedSpot: BoardLayout.Spot? {
        spots.first { $0.piece.id == draws.selection }
    }

    private func handle(_ frame: CGRect, scale: Double, origin: CGPoint) -> some View {
        let size = CGFloat(Tokens.Spacing.step8)
        return Rectangle()
            .fill(appearance.color(\.focus))
            .frame(width: size, height: size)
            .position(x: origin.x + frame.maxX * scale, y: origin.y + frame.maxY * scale)
            .allowsHitTesting(false)
    }

    private func page(_ point: CGPoint, scale: Double, origin: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale)
    }

    private func hit(_ point: CGPoint, scale: Double) -> BoardLayout.Spot? {
        spots.reversed().first { $0.frame.insetBy(dx: -Tokens.Size.snapDistance / scale, dy: -Tokens.Size.snapDistance / scale).contains(point) }
    }

    private func pointer(scale: Double, origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                let start = page(value.startLocation, scale: scale, origin: origin)
                let now = page(value.location, scale: scale, origin: origin)
                if grip == nil { grip = take(start, scale: scale) }
                guard hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart, let grip else { return }
                follow(grip, by: CGSize(width: now.x - start.x, height: now.y - start.y))
            }
            .onEnded { value in
                defer { grip = nil }
                guard hypot(value.translation.width, value.translation.height) < Tokens.Size.dragStart else { return }
                draws.selection = hit(page(value.location, scale: scale, origin: origin), scale: scale)?.piece.id
            }
    }

    private func take(_ point: CGPoint, scale: Double) -> Grip? {
        guard let page = draws.shownPage else { return nil }
        let reach = Tokens.Size.snapDistance / scale
        if let spot = selectedSpot, page.isCollage, hypot(point.x - spot.frame.maxX, point.y - spot.frame.maxY) <= reach {
            return .size(id: spot.piece.id, width: spot.piece.width, height: spot.piece.height)
        }
        guard let spot = hit(point, scale: scale) else { return nil }
        draws.selection = spot.piece.id
        if NSEvent.modifierFlags.contains(.option) { return .crop(id: spot.piece.id, x: spot.piece.cropX, y: spot.piece.cropY) }
        guard page.isCollage else { return nil }
        draws.raisePiece(spot.piece.id)
        return .move(id: spot.piece.id, x: spot.piece.x, y: spot.piece.y)
    }

    private func follow(_ grip: Grip, by shift: CGSize) {
        let geometry = draws.boardGeometry
        let area = geometry.content
        switch grip {
        case .move(let id, let x, let y):
            draws.editPiece(id, key: "move") { piece in
                piece.x = geometry.snapped(x + shift.width / area.width)
                piece.y = geometry.snapped(y + shift.height / area.height)
            }
        case .size(let id, let width, let height):
            draws.editPiece(id, key: "size") { piece in
                piece.width = max(geometry.snapped(width + shift.width / area.width), 1 / max(geometry.setup.snapSteps, 1))
                if let height { piece.height = max(height + shift.height / area.height, 1 / max(geometry.setup.snapSteps, 1)) }
            }
        case .crop(let id, let x, let y):
            draws.editPiece(id, key: "crop") { piece in
                piece.cropX = min(max(x - shift.width / area.width, 0), 1)
                piece.cropY = min(max(y - shift.height / area.height, 0), 1)
            }
        }
    }

    static func urls(_ providers: [NSItemProvider]) async -> [URL] {
        var found: [URL] = []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            let url: URL? = await withCheckedContinuation { done in
                _ = provider.loadObject(ofClass: URL.self) { url, _ in done.resume(returning: url) }
            }
            if let url, let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .image) { found.append(url) }
        }
        return found
    }
}
