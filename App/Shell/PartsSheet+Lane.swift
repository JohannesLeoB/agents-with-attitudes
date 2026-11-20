import Chrome
import Core
import Design
import Shell
import SwiftUI

extension PartsSheet {
    struct Item: Identifiable {
        let id: Int
        let name: String
    }

    var laneParts: [Part] {
        [laneHead, headerTitle, headToolButton, laneRail, laneRow, richRow, rowActions, counter, hairline, sectionHead, rowsOrTiles, addTile, dropSpot, treeLine, treeField]
    }

    private func search(active: Bool) -> HeadSearch {
        HeadSearch(query: .constant(active ? sample.query : ""), active: active, placeholder: text(sample.placeholder), labelKey: "mail.search.label", toggle: {}, submit: {})
    }

    private func tool(_ glyph: Icon, selected: Bool = false, label: String? = nil) -> HeadTool {
        HeadTool(help: glyph.rawValue, glyph: glyph, selected: selected, label: label.map { text($0) }, action: {})
    }

    private var fold: LaneFold { LaneFold(desk: desk, lane: .center, name: sample.area) }

    private var laneHead: Part {
        Part(name: "LaneHead", group: "lane", variants: [
            variant("title", ["lane": "center", "title": "HeaderTitle", "fold": "LaneFold"], width: lane) {
                LaneHead(lane: .center, fold: fold) { HeaderTitle(text: text(sample.area)) }
            },
            variant("slots", ["lane": "center", "title": "HeaderTitle + count", "search": "closed", "filter": "rest", "view": "grid",
                              "fold": "LaneFold"], width: lane) {
                LaneHead(lane: .center, search: search(active: false), filter: tool(.filter), view: tool(.grid), fold: fold) {
                    HeaderTitle(text: text(sample.area), count: sample.count)
                }
            },
            variant("search", ["lane": "center", "search": "active", "filter": "rest", "fold": "LaneFold"], width: lane) {
                LaneHead(lane: .center, search: search(active: true), filter: tool(.filter), fold: fold) { HeaderTitle(text: text(sample.area)) }
            },
            variant("filterOn", ["lane": "center", "filter": "selected + label", "view": "grid selected"], width: lane) {
                LaneHead(lane: .center, filter: tool(.filter, selected: true, label: sample.rows[0]), view: tool(.grid, selected: true)) {
                    HeaderTitle(text: text(sample.area))
                }
            },
            variant("actions", ["lane": "leading", "actions": "SymbolButton compose"], width: lane) {
                LaneHead(lane: .leading, fold: LaneFold(desk: desk, lane: .leading, name: sample.area)) {
                    HeaderTitle(text: text(sample.area))
                } actions: {
                    SymbolButton(help: sample.action, glyph: .compose, action: {})
                }
            },
            variant("scrolled", ["scrolled": "true"], width: lane) {
                LaneHead(scrolled: true, lane: .center, fold: fold) { HeaderTitle(text: text(sample.area)) }
            },
            variant("empty", ["slots": "none"], width: lane) {
                LaneHead(lane: .trailing) { EmptyView() }
            }
        ])
    }

    private var headerTitle: Part {
        Part(name: "HeaderTitle", group: "lane", variants: [
            variant("rest", ["text": sample.area]) { HeaderTitle(text: text(sample.area)) },
            variant("count", ["count": sample.count]) { HeaderTitle(text: text(sample.area), count: sample.count) },
            variant("menu", ["menu": "entries"]) { HeaderTitle(text: text(sample.area), menu: { [] }) },
            variant("long", ["text": "long"], width: lane / 2) { HeaderTitle(text: text(sample.longLabel)) }
        ])
    }

    private var headToolButton: Part {
        Part(name: "HeadToolButton", group: "lane", variants: [
            variant("rest", ["glyph": "filter"]) { HeadToolButton(tool: tool(.filter)).environment(\.headTool, true) },
            variant("selected", ["selected": "true"]) { HeadToolButton(tool: tool(.filter, selected: true)).environment(\.headTool, true) },
            variant("selectedLabel", ["selected": "true", "label": sample.rows[0]]) {
                HeadToolButton(tool: tool(.filter, selected: true, label: sample.rows[0])).environment(\.headTool, true)
            }
        ])
    }

    private func railMarks(dot: Bool) -> [RailMark] {
        [
            RailMark(id: "a", face: .text(sample.letters), help: text(sample.area), selected: true, action: {}),
            RailMark(id: "b", face: .icon(.inbox), help: text(sample.row(0)), selected: false, dot: dot, action: {}),
            RailMark(id: "c", face: .icon(.sent), help: text(sample.row(2)), selected: false, action: {}),
            RailMark(id: "d", face: .icon(.plus), help: text(sample.action), selected: false, accent: true, action: {})
        ]
    }

    private var laneRail: Part {
        let height = Raster.head + Raster.row * Double(railMarks(dot: false).count + sample.rasterRows / 2)
        return Part(name: "LaneRail", group: "lane", variants: [
            variant("rest", ["marks": "3 + accent", "selected": "first"], width: Tokens.Size.foldedWidth, height: height) {
                LaneRail(marks: railMarks(dot: false))
            },
            variant("dot", ["dot": "second"], width: Tokens.Size.foldedWidth, height: height) { LaneRail(marks: railMarks(dot: true)) }
        ])
    }

    private var laneRow: Part {
        Part(name: "LaneRow", group: "rows", variants: [
            variant("rest", ["glyph": "inbox", "count": sample.count], width: lane) {
                LaneRow(glyph: .inbox, label: text(sample.row(0)), selected: false, count: sample.count, action: {})
            },
            variant("selected", ["selected": "true", "count": sample.count], width: lane) {
                LaneRow(glyph: .inbox, label: text(sample.row(0)), selected: true, count: sample.count, action: {})
            },
            variant("letters", ["letters": sample.letters], width: lane) {
                LaneRow(letters: sample.letters, label: text(sample.person), selected: false, action: {})
            },
            variant("lettersSelected", ["letters": sample.letters, "selected": "true"], width: lane) {
                LaneRow(letters: sample.letters, label: text(sample.person), selected: true, action: {})
            },
            variant("nested", ["level": "1"], width: lane) {
                LaneRow(path: Icon.folder.path, label: text(sample.project(0)), selected: false, level: 1, action: {})
            },
            variant("signalCount", ["countTone": "signal"], width: lane) {
                LaneRow(glyph: .flag, label: text(sample.row(1)), selected: false, count: sample.smallCount, countTone: \.signal, action: {})
            },
            variant("long", ["label": "long"], width: lane) {
                LaneRow(glyph: .docText, label: text(sample.longLabel), selected: false, count: sample.count, action: {})
            }
        ])
    }

    private func rich(selected: Bool = false, marked: Bool = false, menuOpen: Bool = false, separated: Bool = false,
                      face: MarkFace? = nil) -> some View {
        RichRow(selected: selected, marked: marked, menuOpen: menuOpen, separated: separated) {
            Mark(face ?? .text(sample.initials), inverted: selected)
        } title: {
            text(sample.person)
                .designText(selected ? \.onInverse : \.ink, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
        } meta: {
            text(sample.time).designText(selected ? \.onInverseTertiary : \.inkTertiary, size: Tokens.TextSize.small).monospacedDigit()
        } lines: {
            VStack(alignment: .leading, spacing: 0) {
                text(sample.subject).designText(selected ? \.onInverse : \.ink, size: Tokens.TextSize.body).lineLimit(1)
                text(sample.preview).designText(selected ? \.onInverseSecondary : \.inkTertiary, size: Tokens.TextSize.body)
                    .lineLimit(SheetValues.previewLines)
            }
        }
    }

    private var richRow: Part {
        Part(name: "RichRow", group: "rows", variants: [
            variant("rest", ["mark": "text", "lines": "subject + preview"], width: lane) { rich() },
            variant("selected", ["selected": "true"], width: lane) { rich(selected: true) },
            variant("logo", ["mark": "logo"], width: lane) { rich(face: logo("dhl")) },
            variant("marked", ["marked": "true"], width: lane) { rich(marked: true) },
            variant("menuOpen", ["menuOpen": "true (looks like hover)"], width: lane) { rich(menuOpen: true) },
            variant("separated", ["separated": "true"], width: lane) {
                VStack(spacing: 0) {
                    rich(separated: true)
                    rich(separated: true)
                }
            }
        ])
    }

    private var rowActions: Part {
        Part(name: "RowActions", group: "rows", variants: [
            variant("rest", ["actions": "archive, trash"]) {
                RowActions {
                    RowAction(help: Icon.archive.rawValue, glyph: .archive, action: {})
                    RowAction(help: Icon.trash.rawValue, glyph: .trash, action: {})
                }
            },
            variant("selected", ["rowSelected": "true"], ground: \.inverse) {
                RowActions {
                    RowAction(help: Icon.archive.rawValue, glyph: .archive, action: {})
                    RowAction(help: Icon.trash.rawValue, glyph: .trash, action: {})
                }
                .environment(\.rowSelected, true)
            }
        ])
    }

    private var counter: Part {
        Part(name: "Counter", group: "marks", variants: [
            variant("rest", ["value": sample.count]) { Counter(value: sample.count) },
            variant("ringed", ["ringTone": "lineStrong"]) { Counter(value: sample.count, ringTone: \.lineStrong) },
            variant("signal", ["tone": "signal"]) { Counter(value: sample.smallCount, tone: \.signal) }
        ])
    }

    private var hairline: Part {
        Part(name: "Hairline", group: "lane", variants: [
            variant("line", ["tone": "line"], width: lane) { Hairline() },
            variant("lineStrong", ["tone": "lineStrong"], width: lane) { Hairline(tone: \.lineStrong) }
        ])
    }

    private var sectionHead: Part {
        Part(name: "SectionHead", group: "rows", variants: [
            variant("rest", ["text": sample.section], width: lane) { SectionHead(text: text(sample.section)) },
            variant("detail", ["detail": sample.sectionDetail], width: lane) {
                SectionHead(text: text(sample.section), detail: text(sample.sectionDetail))
            },
            variant("accessory", ["accessory": "TextButton quiet compact"], width: lane) {
                SectionHead(text: text(sample.section)) {
                    TextButton(label: text(sample.button), kind: .quiet, size: .compact, action: {})
                }
            }
        ])
    }

    private var items: [Item] { sample.projects.enumerated().map { Item(id: $0.offset, name: $0.element) } }

    private func entry(_ item: Item) -> OverviewEntry {
        OverviewEntry(id: String(item.id), mark: .text(Initials.from(item.name)), headline: text(item.name), meta: text(sample.projectMeta),
                      highlighted: item.id == 0, body: sample.subject, preview: sample.preview, current: false, choose: {})
    }

    private var rowsOrTiles: Part {
        let groups = [RowsGroup(id: "today", label: text(sample.section), items: items)]
        let size = OverviewSize.small
        let rowsHeight = Raster.contentTop * 2 + Raster.section + Raster.row * Double(items.count)
        let columns = 2.0
        let tileWidth = size.tileMinWidth * columns + Raster.listInset * (columns + 1)
        let tilesHeight = Raster.onFirstLine(Raster.head) + Raster.section + (size.tileHeight + Raster.listInset) * columns + Raster.listInset
        return Part(name: "RowsOrTiles", group: "rows", variants: [
            variant("rows", ["layout": "rows", "groups": "1 with label"], width: lane, height: rowsHeight) {
                RowsOrTiles(groups: groups, layout: .rows, size: size) { item in
                    LaneRow(glyph: .folder, label: text(item.name), selected: item.id == 1, action: {})
                } tile: { item in
                    OverviewTile(entry: entry(item), index: item.id, size: size, hot: false, dimmed: false, still: true, aim: { _ in })
                }
            },
            variant("tiles", ["layout": "tiles", "size": "small"], width: tileWidth, height: tilesHeight) {
                RowsOrTiles(groups: groups, layout: .tiles, size: size) { item in
                    LaneRow(glyph: .folder, label: text(item.name), selected: false, action: {})
                } tile: { item in
                    OverviewTile(entry: entry(item), index: item.id, size: size, hot: false, dimmed: false, still: true, aim: { _ in })
                }
            }
        ])
    }

    private var addTile: Part {
        let size = OverviewSize.small
        let tile = size.tileMinWidth + Raster.listInset * 2
        return Part(name: "AddTile", group: "rows", variants: [
            variant("rowRest", ["layout": "rows", "state": "rest"], width: lane) {
                AddTile(label: text(sample.addLabel), layout: .rows, action: {})
            },
            variant("rowHover", ["layout": "rows", "state": "hover"], width: lane) {
                AddTile(label: text(sample.addLabel), layout: .rows, hot: true, action: {})
            },
            variant("rowDisabled", ["layout": "rows", "state": "disabled"], width: lane) {
                AddTile(label: text(sample.addLabel), layout: .rows, disabled: true, action: {})
            },
            variant("tileRest", ["layout": "tiles", "size": "small", "state": "rest"], width: tile) {
                AddTile(label: text(sample.addLabel), layout: .tiles, size: size, action: {})
            },
            variant("tileHover", ["layout": "tiles", "size": "small", "state": "hover"], width: tile) {
                AddTile(label: text(sample.addLabel), layout: .tiles, size: size, hot: true, action: {})
            },
            variant("tileDisabled", ["layout": "tiles", "size": "small", "state": "disabled"], width: tile) {
                AddTile(label: text(sample.addLabel), layout: .tiles, size: size, disabled: true, action: {})
            }
        ])
    }

    private var dropSpot: Part {
        let size = OverviewSize.small
        let tile = size.tileMinWidth + Raster.listInset * 2
        return Part(name: "DropSpot", group: "rows", variants: [
            variant("rest", ["place": "none"], width: lane) {
                LaneRow(glyph: .flag, label: text(sample.row(1)), selected: false, action: {}).dropMark(nil)
            },
            variant("onto", ["place": "onto"], width: lane) {
                LaneRow(glyph: .flag, label: text(sample.row(1)), selected: false, action: {}).dropMark(.onto)
            },
            variant("before", ["place": "before", "axis": "vertical"], width: lane) {
                LaneRow(glyph: .folder, label: text(sample.project(0)), selected: false, action: {}).dropMark(.before)
            },
            variant("after", ["place": "after", "axis": "vertical"], width: lane) {
                LaneRow(glyph: .folder, label: text(sample.project(0)), selected: false, action: {}).dropMark(.after)
            },
            variant("tileBefore", ["place": "before", "axis": "horizontal"], width: tile) {
                AddTile(label: text(sample.addLabel), layout: .tiles, size: size, action: {}).dropMark(.before, axis: .horizontal)
            }
        ])
    }

    private var treeLine: Part {
        Part(name: "TreeLine", group: "rows", variants: [
            variant("open", ["level": "0", "open": "true"], width: lane) {
                TreeLine(level: 0, glyph: .folder, label: text(sample.tree[0]), meta: text(sample.count), open: true) { EmptyView() }
            },
            variant("closed", ["level": "1", "open": "false"], width: lane) {
                TreeLine(level: 1, glyph: .folder, label: text(sample.tree[1]), open: false) { EmptyView() }
            },
            variant("leaf", ["level": "2"], width: lane) {
                TreeLine(level: 2, glyph: .doc, label: text(sample.tree.last ?? ""), meta: text(sample.fileSize)) { EmptyView() }
            },
            variant("faint", ["faint": "true"], width: lane) {
                TreeLine(level: 1, glyph: .folder, label: text(sample.tree[sample.tree.count - 2]), faint: true) { EmptyView() }
            }
        ])
    }

    private var treeField: Part {
        Part(name: "TreeField", group: "rows", variants: [
            variant("editing", ["level": "1"], width: lane) {
                TreeField(level: 1, glyph: .folder) {
                    InputField(text: .constant(sample.tree[1]), placeholder: nil, labelKey: "projects.folder.name")
                } trailing: {
                    RowAction(help: "", glyph: .trash, action: {})
                }
            },
            variant("quiet", ["level": "2", "keepsTrailing": "false"], width: lane) {
                TreeField(level: 2, glyph: .folder, keepsTrailing: false) {
                    InputField(text: .constant(sample.tree[2]), placeholder: nil, labelKey: "projects.folder.name")
                } trailing: {
                    RowAction(help: "", glyph: .trash, action: {})
                }
            }
        ])
    }
}
