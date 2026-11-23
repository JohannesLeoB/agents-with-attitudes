import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI

enum CabinetFigure {
    static func faces(_ faces: [Face2D]) -> [IsoFace] {
        faces.compactMap { face in
            switch face.facing {
            case .top: IsoFace(points: face.poly, shade: .top)
            case .side: IsoFace(points: face.poly, shade: .side)
            case .front: IsoFace(points: face.poly, shade: .front)
            case .ground: nil
            }
        }
    }
}

struct CabinetLibrary: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag
    let query: String
    @State private var frames = Frames()
    @State private var renaming: LibraryCabinet?
    @State private var newName = ""
    @State private var openGroup: CabinetGroup??

    @MainActor
    final class Frames {
        var known: [String: CGRect] = [:]
    }

    var body: some View {
        let cabinets = found
        if cabinets.isEmpty {
            Text(verbatim: appearance.string(query.isEmpty ? "draws.library.empty" : "draws.library.none"))
                .designText(\.inkTertiary, Tokens.TextStyle.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Raster.rowInset)
        }
        Color.clear.frame(height: 0)
            .alert(appearance.text("draws.own.rename"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField(appearance.string("draws.own.name"), text: $newName)
                Button(appearance.string("draws.own.rename.done")) {
                    if let renaming { draws.renameOwn(renaming, to: newName) }
                    renaming = nil
                }
                Button(appearance.string("draws.own.cancel"), role: .cancel) { renaming = nil }
            }
        ForEach(CabinetGroup.allCases) { group in
            let members = cabinets.filter { $0.group == group }
            if !members.isEmpty {
                let open = !query.isEmpty || (openGroup ?? CabinetGroup.allCases.first) == group
                FoldSection(text: appearance.text(group.key), detail: Text(verbatim: Format.number(members.count)), open: open, toggle: {
                    withAnimation(appearance.ease(Tokens.Duration.expand)) { openGroup = open ? .some(nil) : group }
                }) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.pictureGridMinimum)), spacing: Raster.listInset)],
                              spacing: Raster.listInset) {
                        ForEach(members) { cabinet in
                            tile(cabinet)
                        }
                    }
                }
            }
        }
    }

    private var found: [LibraryCabinet] {
        let words = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = draws.library()
        guard !words.isEmpty else { return all }
        return all.filter { cabinet in
            [cabinet.name, cabinet.code, cabinet.groupName, cabinet.library, cabinet.appliance].contains { $0.localizedStandardContains(words) }
        }
    }

    private func tile(_ cabinet: LibraryCabinet) -> some View {
        let width = draws.width(of: cabinet)
        let own = draws.isOwn(cabinet)
        let help = own ? appearance.string("draws.own.cabinet") : Format.join([cabinet.groupName, cabinet.code, cabinet.library])
        return PictureTile(figure: IsoFigure(faces: CabinetFigure.faces(draws.figure(cabinet))), title: Text(verbatim: cabinet.name),
                           meta: Text(verbatim: appearance.format("draws.value.mm", Format.number(width))))
            .opacity(drag.lifted(.cabinet(cabinet)) ? Tokens.Opacity.dragSource : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                frames.known[cabinet.id] = frame
                drag.tile = frame.size
            }
            .onTapGesture { draws.place(cabinet, zone: draws.selectedZone, at: draws.segments.isEmpty ? 0 : draws.selectedSegment + 1) }
            .gesture(DragGesture(minimumDistance: CGFloat(Tokens.Size.dragStart), coordinateSpace: .global)
                .onChanged { value in
                    if drag.phase == .idle {
                        drag.appearance = appearance
                        guard let frame = frames.known[cabinet.id], drag.lift(.cabinet(cabinet), from: frame, pointer: value.startLocation) else { return }
                    }
                    guard drag.load == .cabinet(cabinet) else { return }
                    drag.follow(value.location)
                }
                .onEnded { _ in
                    drag.release()
                    guard drag.load == .cabinet(cabinet) else { return }
                    drag.drop(into: draws)
                })
            .overlay {
                if own {
                    RightClickOverlay { point in
                        MenuPanel.shared.show(entries: ownEntries(cabinet), anchor: .point(point), window: NSApp.keyWindow, appearance: appearance)
                    }
                }
            }
            .help(Text(verbatim: help))
            .accessibilityLabel(Text(verbatim: cabinet.name))
            .accessibilityHint(appearance.text("draws.library.add"))
    }

    private func ownEntries(_ cabinet: LibraryCabinet) -> [MenuEntry] {
        var entries: [MenuEntry] = [.row(MenuItem(id: "own.rename", label: appearance.text("draws.own.rename")) {
            newName = cabinet.name
            renaming = cabinet
        })]
        if draws.selected != nil {
            entries.append(.row(MenuItem(id: "own.replace", label: appearance.text("draws.own.replace")) { draws.replaceOwn(cabinet) }))
        }
        entries.append(.separator(id: "own.line"))
        entries.append(.row(MenuItem(id: "own.remove", label: appearance.text("draws.own.remove"), danger: true) { draws.removeOwn(cabinet) }))
        return entries
    }
}
