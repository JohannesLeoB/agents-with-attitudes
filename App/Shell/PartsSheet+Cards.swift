import AppKit
import Chrome
import Core
import Design
import Shell
import SwiftUI

extension PartsSheet {
    enum Command: String, CaseIterable, Sendable {
        case send, reply, forward, archive, flag, pin, print, trash

        var glyph: Icon? { Icon(rawValue: rawValue) }
    }

    var cardParts: [Part] {
        [overviewTile, overviewGrid, cardHeader, cardHeadButton, cardFace, cardStack, cardDeck, deckHead, deckLeaf, deckToggle, deckFlight,
         glassSheet, glassSearch, anchoredMenu, menuRow, commandHead, commandFoot, pictureTile, pictureMark, dragImage, columnBoard, boardCard]
    }

    private struct BoardSample: Identifiable {
        let id: Int
        let title: String
    }

    private struct BoardPayload: Codable, Transferable, Sendable {
        let id: Int

        static var transferRepresentation: some TransferRepresentation {
            CodableRepresentation(contentType: .json)
        }
    }

    private var columnBoard: Part {
        let columns = sample.board.enumerated().map { index, title in
            BoardColumn(id: title, title: text(title),
                        items: sample.projects.indices.filter { $0 % sample.board.count == index }.map { BoardSample(id: $0, title: sample.projects[$0]) })
        }
        let width = (Tokens.Size.boardColumn + Tokens.Spacing.step8) * Double(columns.count) + Raster.listInset * 2
        return Part(name: "ColumnBoard", group: "cards", variants: [
            variant("phases", ["columns": String(columns.count), "drop": "column"], width: width, height: Tokens.Size.listMinHeight + Raster.head) {
                ColumnBoard(columns: columns, payload: { BoardPayload(id: $0.id) }, drop: { _, _ in }) { item in
                    BoardCard(title: text(item.title), meta: text(sample.projectMeta), selected: item.id == 0) {}
                }
            }
        ])
    }

    private var boardCard: Part {
        Part(name: "BoardCard", group: "cards", variants: [
            variant("rest", ["meta": "true"], width: Tokens.Size.boardColumn) {
                BoardCard(title: text(sample.subject), meta: text(sample.projectMeta)) {}
            },
            variant("selected", ["selected": "true"], width: Tokens.Size.boardColumn) {
                BoardCard(title: text(sample.longLabel), meta: text(sample.person), selected: true) {}
            }
        ])
    }

    private var pictureTile: Part {
        let width = OverviewSize.small.tileMinWidth
        let picture = NSApp.applicationIconImage
        return Part(name: "PictureTile", group: "cards", variants: [
            variant("picture", ["image": "app icon", "meta": sample.fileSize], width: width) {
                PictureTile(image: picture, glyph: .render, title: text(sample.file), meta: text(sample.fileSize))
            },
            variant("glyph", ["image": "none"], width: width) {
                PictureTile(image: nil, glyph: .docText, title: text(sample.file), meta: text(sample.fileSize))
            },
            variant("selected", ["selected": "true"], width: width) {
                PictureTile(image: picture, glyph: .render, title: text(sample.file), meta: text(sample.fileSize), selected: true)
            },
            variant("faint", ["faint": "true", "badge": sample.badge], width: width) {
                PictureTile(image: nil, glyph: .render, title: text(sample.file), meta: text(sample.fileSize), badge: text(sample.badge), faint: true)
            },
            variant("figure", ["figure": "IsoFigure"], width: width) {
                PictureTile(figure: IsoFigure(faces: PartsSheet.figure("base")), title: text(sample.file), meta: text(sample.fileSize))
            }
        ])
    }

    private var pictureMark: Part {
        let picture = NSApp.applicationIconImage
        return Part(name: "PictureMark", group: "marks", variants: [
            variant("picture", ["image": "app icon"]) { PictureMark(image: picture, glyph: .render) },
            variant("glyph", ["image": "none"]) { PictureMark(image: nil, glyph: .docText) },
            variant("faint", ["faint": "true"]) { PictureMark(image: picture, glyph: .render, faint: true) },
            variant("inverted", ["inverted": "true"], ground: \.inverse) { PictureMark(image: nil, glyph: .docText, inverted: true) },
            variant("row", ["side": "pictureRow"]) { PictureMark(image: picture, glyph: .render, side: Tokens.Size.pictureRow) }
        ])
    }

    private var dragImage: Part {
        let picture = NSApp.applicationIconImage
        return Part(name: "DragImage", group: "cards", variants: [
            variant("rest", ["content": "PictureMark + title + meta"], ground: \.ground) {
                DragImage {
                    HStack(spacing: Raster.markGap) {
                        PictureMark(image: picture, glyph: .render)
                        VStack(alignment: .leading, spacing: 0) {
                            text(sample.file).designText(\.ink, Tokens.TextStyle.bodyEmphasis).lineLimit(1)
                            text(sample.fileSize).designText(\.inkTertiary, Tokens.TextStyle.caption).lineLimit(1)
                        }
                    }
                }
            }
        ])
    }

    private func overview(_ index: Int, highlighted: Bool = false, current: Bool = false, badge: Bool = false, close: Bool = false,
                          commands: Bool = false, mark: MarkFace? = nil) -> OverviewEntry {
        let name = sample.project(index)
        let actions = commands ? [OverviewCommand(id: "archive", help: Icon.archive.rawValue, icon: .archive, tone: \.inkSecondary, run: {}),
                                  OverviewCommand(id: "trash", help: Icon.trash.rawValue, icon: .trash, tone: \.signal, run: {})] : []
        return OverviewEntry(id: String(index), mark: mark ?? .text(Initials.from(name)), headline: text(name), meta: text(sample.projectMeta),
                             highlighted: highlighted, body: sample.subject, preview: sample.preview, badge: badge ? text(sample.badge) : nil,
                             current: current, close: close ? {} : nil, commands: actions, choose: {})
    }

    private func tile(_ entry: OverviewEntry, size: OverviewSize = .medium, hot: Bool = false) -> some View {
        OverviewTile(entry: entry, index: 0, size: size, hot: hot, dimmed: false, entrance: false, hover: .lift, aim: { _ in })
    }

    private var overviewTile: Part {
        let medium = OverviewSize.medium.tileMinWidth
        return Part(name: "OverviewTile", group: "cards", variants: [
            variant("rest", ["size": "medium"], width: medium) { tile(overview(0)) },
            variant("hot", ["hot": "true (hover)", "commands": "archive, trash"], width: medium) { tile(overview(0, commands: true), hot: true) },
            variant("current", ["current": "true", "close": "CardHeadButton"], width: medium) { tile(overview(1, current: true, close: true)) },
            variant("highlighted", ["highlighted": "true", "badge": sample.badge], width: medium) {
                tile(overview(1, highlighted: true, badge: true))
            },
            variant("small", ["size": "small"], width: OverviewSize.small.tileMinWidth) { tile(overview(1), size: .small) },
            variant("smallLogo", ["size": "small", "mark": "logo"], width: OverviewSize.small.tileMinWidth) {
                tile(overview(1, mark: logo("clockodo")), size: .small)
            },
            variant("large", ["size": "large"], width: OverviewSize.large.tileMinWidth) { tile(overview(1), size: .large) }
        ])
    }

    private var overviewGrid: Part {
        let size = OverviewSize.small
        let columns = 2.0
        let width = size.tileMinWidth * columns + Raster.listInset * (columns + 1)
        let height = Raster.onFirstLine(Raster.head) + Raster.section + (size.tileHeight + Tokens.Spacing.step8) * columns + Raster.listInset
        let entries = sample.projects.indices.map { overview($0, highlighted: $0 == 0) }
        return Part(name: "OverviewGrid", group: "cards", variants: [
            variant("grouped", ["size": "small", "groups": "1 with label"], width: width, height: height) {
                OverviewGrid(groups: [OverviewGroup(id: "today", label: text(sample.section), entries: entries)], size: size, hot: nil, entrance: false, hover: .lift,
                             aim: { _ in })
            }
        ])
    }

    private func header(front: Bool, dot: Bool = false, close: Bool = true) -> some View {
        Themed { appearance in
            CardHeader(front: front, ink: appearance.color(\.ink), dot: dot ? AlertDot() : nil) {
                text(sample.initials)
            } title: {
                text(sample.person).designText(\.ink, Tokens.TextStyle.bodyEmphasis).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            } meta: {
                text(sample.time).designText(\.inkTertiary, Tokens.TextStyle.caption).monospacedDigit()
            } trailing: {
                if close { CardHeadButton(help: Icon.close.rawValue, glyph: .close, ink: appearance.color(\.ink), action: {}) }
            }
        }
    }

    private var cardHeader: Part {
        Part(name: "CardHeader", group: "cards", variants: [
            variant("front", ["front": "true", "trailing": "close"], width: lane) { header(front: true) },
            variant("back", ["front": "false"], width: lane) { header(front: false) },
            variant("dot", ["dot": "AlertDot"], width: lane) { header(front: true, dot: true) },
            variant("bare", ["trailing": "none"], width: lane) { header(front: true, close: false) }
        ])
    }

    private var cardHeadButton: Part {
        Part(name: "CardHeadButton", group: "buttons", variants: [
            variant("rest", ["dim": "true"]) {
                Themed { CardHeadButton(help: Icon.close.rawValue, glyph: .close, ink: $0.color(\.ink), action: {}) }
            },
            variant("full", ["dim": "false"]) {
                Themed { CardHeadButton(help: Icon.close.rawValue, glyph: .close, ink: $0.color(\.ink), dim: false, action: {}) }
            },
            variant("disabled", ["disabled": "true"]) {
                Themed { CardHeadButton(help: Icon.close.rawValue, glyph: .close, ink: $0.color(\.ink), disabled: true, action: {}) }
            }
        ])
    }

    private func face(depth: Int, lacquered: Bool = false, last: Bool = true) -> some View {
        CardFace(depth: depth, lacquered: lacquered, last: last, bring: {}) { ink in
            CardHeader(front: depth == 0, ink: ink) {
                text(sample.initials)
            } title: {
                text(sample.subject).typeStyle(Tokens.TextStyle.bodyEmphasis).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            } meta: {
                text(sample.time).typeStyle(Tokens.TextStyle.caption).opacity(Tokens.Opacity.cardMeta)
            } trailing: {
                CardHeadButton(help: Icon.close.rawValue, glyph: .close, ink: ink, action: {})
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                FieldRow(label: text(sample.fieldLabel), sub: text(sample.fieldSub)) { text(sample.fieldValue) }
                text(sample.preview).designText(\.ink).padding(Raster.markEdge)
            }
        }
    }

    private var cardFace: Part {
        let height = Raster.head * Double(sample.rasterRows) / 2
        return Part(name: "CardFace", group: "cards", variants: [
            variant("front", ["depth": "0"], width: lane, height: height) { face(depth: 0) },
            variant("back", ["depth": "1"], width: lane, height: Raster.head * 2) { face(depth: 1, last: false) },
            variant("frontLacquered", ["depth": "0", "lacquered": "true"], width: lane, height: height) { face(depth: 0, lacquered: true) },
            variant("backLacquered", ["depth": "2", "lacquered": "true"], width: lane, height: Raster.head * 2) {
                face(depth: 2, lacquered: true, last: false)
            }
        ])
    }

    private var cardStack: Part {
        let height = Raster.head * Double(sample.rasterRows) / 2
        return Part(name: "CardStack", group: "cards", variants: [
            variant("empty", ["order": "[]"], width: lane, height: height) {
                CardStack(order: [Int](), overviewOpen: false) { _, depth in face(depth: depth) } overview: { EmptyView() }
            },
            variant("three", ["order": "3 cards"], width: lane, height: height) {
                CardStack(order: Array(sample.projects.indices.dropLast()), overviewOpen: false) { item, depth in
                    face(depth: depth, lacquered: false, last: item == 0)
                } overview: { EmptyView() }
            }
        ])
    }

    private func deckEntries(alert: Bool) -> [DeckEntry] {
        sample.projects.indices.dropLast().map { index in
            let name = sample.project(index)
            return DeckEntry(id: String(index), mark: .text(Initials.from(name)), name: name, help: name, alert: alert && index == 1, alertHint: name,
                             menuTitle: name, faint: index == sample.projects.count - 2)
        }
    }

    private func deck(_ entries: [DeckEntry]) -> some View {
        CardDeck(entries: entries, help: { _, _ in sample.area }, pick: { _ in }) { named in
            DeckHead(glyph: .compose, label: text(sample.action), meta: sample.address, named: named, action: {})
        } glyph: { open in
            StackGlyph(open: open, flap: true)
        }
    }

    private var cardDeck: Part {
        Part(name: "CardDeck", group: "deck", variants: [
            variant("open", ["entries": "3", "faint": "last"], width: lane) { deck(deckEntries(alert: false)) },
            variant("alert", ["alert": "second entry"], width: lane) { deck(deckEntries(alert: true)) },
            variant("empty", ["entries": "0"], width: lane) { deck([]) }
        ])
    }

    private var deckHead: Part {
        Part(name: "DeckHead", group: "deck", variants: [
            variant("named", ["named": "true", "meta": sample.address], width: lane) {
                DeckHead(glyph: .compose, label: text(sample.action), meta: sample.address, named: true, action: {})
            },
            variant("unnamed", ["named": "false"], width: lane) {
                DeckHead(glyph: .compose, label: text(sample.action), meta: sample.address, named: false, action: {})
            }
        ])
    }

    private var deckLeaf: Part {
        let entries = deckEntries(alert: true)
        return Part(name: "DeckLeaf", group: "deck", variants: entries.indices.map { level in
            variant("level" + String(level), ["level": String(level), "alert": String(entries[level].alert), "faint": String(entries[level].faint)],
                    width: lane, height: Deck.row) {
                DeckLeaf(entry: entries[level], level: level, last: level == entries.count - 1, named: true, menu: nil, action: {})
            }
        })
    }

    private var deckToggle: Part {
        Part(name: "DeckToggle", group: "deck", variants: [
            variant("closed", ["open": "false"]) { DeckToggle(open: false, alert: false, help: sample.area) { StackGlyph(open: false, flap: true) } action: {} },
            variant("open", ["open": "true"]) { DeckToggle(open: true, alert: false, help: sample.area) { StackGlyph(open: true, flap: true) } action: {} },
            variant("alert", ["alert": "true"]) { DeckToggle(open: false, alert: true, help: sample.area) { StackGlyph(open: false, flap: true) } action: {} }
        ])
    }

    private var deckFlight: Part {
        let entry = deckEntries(alert: false)[0]
        return Part(name: "DeckFlight", group: "deck", variants: [
            variant("resting", ["lifted": "false", "level": "0"], width: lane, height: Deck.row) { DeckFlight(entry: entry, level: 0, lifted: false) },
            variant("lifted", ["lifted": "true"], width: lane, height: Deck.row) { DeckFlight(entry: entry, level: 0, lifted: true) }
        ])
    }

    private var glassSheet: Part {
        Part(name: "GlassSheet", group: "cards", variants: [
            variant("rest", ["mark": sample.glassMark, "action": sample.button], width: Tokens.Size.dialogWidthSmall + Tokens.Spacing.step24 * 2,
                    ground: \.ground) {
                GlassSheet(mark: text(sample.glassMark), title: text(sample.glassTitle), action: text(sample.button), onAction: {}) {
                    text(sample.glassText).designText(\.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        ])
    }

    private var glassSearch: Part {
        let width = Tokens.Size.dialogWidthMedium + Tokens.Spacing.step24 * 2
        let hits = sample.projects.prefix(2).map { title in
            FindHit(id: title, kind: .project, face: .letters(Initials.from(title)), title: title, meta: sample.time,
                    line: sample.person) {}
        }
        return Part(name: "GlassSearch", group: "cards", variants: [
            variant("empty", ["query": ""], width: width, ground: \.ground) {
                GlassSearch(query: .constant(""), placeholder: text(sample.placeholder), labelKey: "shell.find.label", move: { _ in }, choose: {},
                            close: {}) { EmptyView() }
            },
            variant("results", ["query": sample.query, "hot": "first row"], width: width, ground: \.ground) {
                GlassSearch(query: .constant(sample.query), placeholder: text(sample.placeholder), labelKey: "shell.find.label", move: { _ in },
                            choose: {}, close: {}) {
                    VStack(spacing: 0) {
                        SectionHead(text: text(sample.section))
                        ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                            GlobalSearchRow(hit: hit, hot: index == 0) {}
                        }
                    }
                }
            }
        ])
    }

    private var menuEntries: [MenuEntry] {
        let rows = sample.menu.enumerated().map { index, label in
            MenuEntry.row(MenuItem(id: String(index), label: text(label), meta: index == 1 ? text(sample.menuMeta) : nil,
                                   checked: index == 0, danger: index == sample.menu.count - 1, action: {}))
        }
        return [.head(id: "head", label: text(sample.menuHead))] + rows.dropLast() + [.separator(id: "line")] + rows.suffix(1)
    }

    private var anchoredMenu: Part {
        Part(name: "AnchoredMenu", group: "menus", variants: [
            variant("rest", ["entries": "head, check, meta, separator, danger"]) { AnchoredMenu(entries: menuEntries) },
            variant("fixedWidth", ["width": PartsSheet.points(Tokens.Size.menuMinWidth)]) {
                AnchoredMenu(width: Tokens.Size.menuMinWidth, entries: menuEntries)
            }
        ])
    }

    private var menuRow: Part {
        let item = MenuItem(id: "row", label: text(sample.menu[0]), meta: text(sample.menuMeta), glyph: .folder, action: {})
        return Part(name: "MenuRow", group: "menus", variants: [
            variant("rest", ["glyph": "folder", "meta": "yes"], width: Tokens.Size.menuMinWidth) { MenuRow(row: item) },
            variant("highlighted", ["highlighted": "true"], width: Tokens.Size.menuMinWidth) { MenuRow(row: item, highlighted: true) },
            variant("inverted", ["inverted": "true", "highlighted": "true"], width: Tokens.Size.menuMinWidth, ground: \.inverse) {
                MenuRow(row: item, highlighted: true, inverted: true)
            }
        ])
    }

    private func slots(_ commands: [Command], signal: Command? = nil, off: Command? = nil, accent: Command? = nil) -> [CommandSlot<Command>] {
        commands.enumerated().map { index, command in
            CommandSlot(id: command.rawValue, action: command, priority: commands.count - index, off: command == off, signal: command == signal,
                        accent: command == accent)
        }
    }

    private func head(width: Double) -> some View {
        let plan = CommandBarEngine.plan(main: slots([.reply, .forward, .archive, .flag, .pin, .print], off: .print, accent: .pin),
                                         tail: slots([.trash], signal: .trash), fan: [], fold: [], staticMore: false, width: width)
        return CommandHead(plan: plan, moreHelp: Icon.more.rawValue, glyph: { $0.glyph }, help: { $0.rawValue }, perform: { _ in },
                           more: { _ in [] }) { EmptyView() }
    }

    private func foot(width: Double) -> some View {
        let send = CommandSlot(id: Command.send.rawValue, action: Command.send, priority: 0, cost: Tokens.Size.symbolSize + Tokens.Size.headGap)
        let plan = CommandBarEngine.foot(start: [send] + slots([.reply, .forward, .archive, .flag, .print], off: .print),
                                         end: slots([.trash], signal: .trash), width: width)
        return CommandFoot(plan: plan, moreHelp: Icon.more.rawValue, glyph: { $0.glyph }, help: { $0.rawValue },
                           label: { $0 == .send ? text(sample.action) : nil }, perform: { _, _ in }, more: { _, _ in [] })
    }

    private var commandHead: Part {
        let wide = lane * 2
        return Part(name: "CommandHead", group: "menus", variants: [
            variant("wide", ["width": PartsSheet.points(wide), "pin": "accent", "print": "off", "trash": "signal"], width: wide) { head(width: wide) },
            variant("overflow", ["width": PartsSheet.points(lane), "more": "overflow"], width: lane) { head(width: lane) }
        ])
    }

    private var commandFoot: Part {
        let wide = lane * 2
        return Part(name: "CommandFoot", group: "menus", variants: [
            variant("wide", ["width": PartsSheet.points(wide), "send": "TextButton accent", "print": "off", "trash": "signal"], width: wide) {
                foot(width: wide)
            },
            variant("overflow", ["width": PartsSheet.points(lane), "more": "overflow"], width: lane) { foot(width: lane) }
        ])
    }
}
