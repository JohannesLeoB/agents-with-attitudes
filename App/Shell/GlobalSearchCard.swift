import Chrome
import Design
import Shell
import SwiftUI

struct GlobalSearchCard: View {
    @Environment(\.appearance) private var appearance
    @Bindable var search: GlobalSearch
    @State private var height: CGFloat?

    var body: some View {
        GlassSearch(query: $search.query, placeholder: appearance.text("shell.find.placeholder"), labelKey: "shell.find.label",
                    move: { search.move(down: $0) }, choose: { search.choose() }, close: { search.dismiss() }) {
            if search.typed {
                if search.hits.isEmpty {
                    appearance.text("shell.find.empty")
                        .designText(\.inkTertiary, size: Tokens.TextSize.body)
                        .padding(.horizontal, Raster.rowInset)
                        .frame(height: Raster.row, alignment: .leading)
                } else {
                    results
                }
            }
        }
    }

    private var groups: [RowsGroup<FindHit>] {
        FindKind.allCases.compactMap { kind in
            let members = search.hits.filter { $0.kind == kind }
            return members.isEmpty ? nil : RowsGroup(id: kind.rawValue, label: appearance.text("shell.find.kind." + kind.rawValue), items: members)
        }
    }

    private var results: some View {
        ScrollViewReader { proxy in
            RowsOrTiles(groups: groups, layout: .rows) { hit in
                GlobalSearchRow(hit: hit, hot: search.hot == hit.id) { search.go(hit) }
                    .id(hit.id)
            } tile: { _ in
                EmptyView()
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { _, next in height = next }
            .frame(maxHeight: height ?? .infinity)
            .onChange(of: search.hot) { _, id in
                guard let id else { return }
                withAnimation(appearance.ease(Tokens.Duration.hover)) { proxy.scrollTo(id) }
            }
        }
    }
}

struct GlobalSearchRow: View {
    @Environment(\.appearance) private var appearance
    let hit: FindHit
    let hot: Bool
    let go: () -> Void

    var body: some View {
        let tone = InkSet.of(hot)
        RichRow(selected: hot) {
            face
        } title: {
            Text(verbatim: hit.title)
                .designText(tone.primary, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.middle)
        } meta: {
            Text(verbatim: hit.meta)
                .designText(tone.tertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        } lines: {
            if !hit.line.isEmpty {
                Text(verbatim: hit.line)
                    .designText(tone.secondary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(height: Raster.line, alignment: .leading)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        .onTapGesture(perform: go)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(hot ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { go() }
    }

    @ViewBuilder
    private var face: some View {
        switch hit.face {
        case .letters(let letters):
            Mark(.text(letters), inverted: hot)
        case .glyph(let icon):
            Mark(.icon(icon), inverted: hot)
        case .media(let file):
            MediaThumbnail(file: file, side: Double(Raster.mark)) { image in
                PictureMark(image: image, glyph: MediaText.glyph(file.kind), faint: file.cloud, inverted: hot)
            }
        }
    }
}
