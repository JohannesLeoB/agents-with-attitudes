import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct RichRow<Face: View, Title: View, Meta: View, Lines: View, Actions: View>: View {
    @Environment(\.appearance) private var appearance
    let selected: Bool
    let marked: Bool
    let menuOpen: Bool
    let separated: Bool
    let face: Face
    let title: Title
    let meta: Meta
    let lines: Lines
    let actions: Actions
    @State private var hovering = false

    public init(selected: Bool, marked: Bool = false, menuOpen: Bool = false, separated: Bool = false, @ViewBuilder mark: () -> Face,
                @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta, @ViewBuilder lines: () -> Lines,
                @ViewBuilder actions: () -> Actions) {
        self.selected = selected
        self.marked = marked
        self.menuOpen = menuOpen
        self.separated = separated
        face = mark()
        self.title = title()
        self.meta = meta()
        self.lines = lines()
        self.actions = actions()
    }

    private var ring: Color? {
        if marked { return appearance.color(\.ink) }
        if (hovering || menuOpen) && !selected { return appearance.color(\.lineStrong) }
        return nil
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(alignment: .top, spacing: Raster.markGap) {
            face.frame(minHeight: Raster.row)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Raster.gap) {
                    title
                    Spacer(minLength: 0)
                    meta.opacity(hovering ? 0 : 1)
                }
                .frame(height: Raster.line)
                lines
            }
            .padding(.top, Raster.lineTop)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Raster.rowInset)
        .padding(.bottom, Raster.lineTop)
        .background(shape.fill(selected ? appearance.color(\.inverse) : Color.clear))
        .ring(shape, ring)
        .overlay(alignment: .bottom) {
            if separated {
                Hairline()
                    .padding(.leading, Raster.textEdge - Raster.listInset)
                    .padding(.trailing, Raster.rowInset)
            }
        }
        .overlay(alignment: .topTrailing) {
            if hovering {
                actions
                    .frame(height: Raster.row)
                    .padding(.trailing, Raster.rowInset)
            }
        }
        .environment(\.rowSelected, selected)
        .contentShape(shape)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}

extension RichRow where Actions == EmptyView {
    public init(selected: Bool, marked: Bool = false, menuOpen: Bool = false, separated: Bool = false, @ViewBuilder mark: () -> Face,
                @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta, @ViewBuilder lines: () -> Lines) {
        self.init(selected: selected, marked: marked, menuOpen: menuOpen, separated: separated, mark: mark, title: title, meta: meta,
                  lines: lines) { EmptyView() }
    }
}
