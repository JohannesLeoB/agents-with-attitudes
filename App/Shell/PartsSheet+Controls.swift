import Chrome
import Core
import Design
import Hub
import Shell
import SwiftUI

extension PartsSheet {
    var controlParts: [Part] {
        [mark, alertDot, certaintyDot, glyph, symbolButton, textButton, pillButton, foldingActions, choiceButton, inputField, valueField, toggleSwitch, sliderField, swatches, segmentedControl,
         fieldRow, confirmPill, chip, statTile, attachmentChip, mentionChip, disclosure, stageChip, connectionStatus, spinner, agentPill, textShimmer, toastView,
         selectionBar, blockNotice, notice, contentPlaceholder]
    }

    func logo(_ id: String) -> MarkFace {
        ConnectorCatalogStore.standard.info(id)?.logo.map { .logo($0) } ?? .text(sample.initials)
    }

    private var mark: Part {
        Part(name: "Mark", group: "marks", variants: [
            variant("regular", ["size": "regular", "shape": "circle", "fill": "rest"]) { Mark(.text(sample.initials)) },
            variant("regularIcon", ["face": "icon"]) { Mark(.icon(.inbox)) },
            variant("logoFull", ["face": "logo", "kind": "full"]) { Mark(logo("clockodo")) },
            variant("logoWide", ["face": "logo", "kind": "wide"]) { Mark(logo("dhl")) },
            variant("logoMark", ["face": "logo", "kind": "mark"]) { Mark(logo("google")) },
            variant("logoFilled", ["face": "logo", "fill": "filled"]) { Mark(logo("clockodo"), fill: .filled) },
            variant("logoInverted", ["face": "logo", "inverted": "true"], ground: \.inverse) { Mark(logo("sevdesk"), inverted: true) },
            variant("filled", ["fill": "filled"]) { Mark(.text(sample.initials), fill: .filled) },
            variant("signal", ["fill": "signal"]) { Mark(.text(sample.initials), fill: .signal) },
            variant("inverted", ["inverted": "true"], ground: \.inverse) { Mark(.text(sample.initials), inverted: true) },
            variant("invertedFilled", ["inverted": "true", "fill": "filled"], ground: \.inverse) {
                Mark(.text(sample.initials), fill: .filled, inverted: true)
            },
            variant("ink", ["ink": "mood apricot"]) { Themed { Mark(.text(sample.initials), ink: $0.mood(\.apricot)) } },
            variant("small", ["size": "small"]) { Mark(.text(sample.initials), size: .small) },
            variant("large", ["size": "large"]) { Mark(.text(sample.initials), size: .large) },
            variant("square", ["shape": "square"]) { Mark(.text(sample.initials), shape: .square) },
            variant("squareLarge", ["size": "large", "shape": "square"]) { Mark(.text(sample.heroMark), size: .large, shape: .square) },
            variant("withDot", ["overlay": "AlertDot"]) { Mark(.icon(.inbox)).overlay(alignment: .topTrailing) { AlertDot() } }
        ])
    }

    private var alertDot: Part {
        Part(name: "AlertDot", group: "marks", variants: [
            variant("signal", ["tone": "signal"]) { AlertDot() },
            variant("ink", ["tone": "ink", "backdrop": "lane"]) { AlertDot(tone: \.ink, backdrop: \.lane) }
        ])
    }

    private var certaintyDot: Part {
        let levels: [CertaintyDot.Level] = [.sure, .likely, .guess]
        return Part(name: "CertaintyDot", group: "marks", variants: levels.enumerated().map { index, level in
            variant(String(describing: level), ["level": String(describing: level)]) { CertaintyDot(level: level, label: text(sample.certainty[index])) }
        })
    }

    private var glyph: Part {
        let columns = Array(repeating: GridItem(.fixed(CGFloat(Raster.mark)), spacing: 0), count: Int(lane / Raster.mark))
        return Part(name: "Glyph", group: "marks", variants: [
            variant("all", ["icons": String(Icon.allCases.count), "size": PartsSheet.points(SheetValues.iconSize)], width: lane) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(Icon.allCases, id: \.self) { icon in
                        Themed { Glyph(icon).foregroundStyle($0.color(\.ink)).frame(width: CGFloat(Raster.mark), height: CGFloat(Raster.mark)).help(icon.rawValue) }
                    }
                }
            },
            variant("small", ["size": PartsSheet.points(SheetValues.smallIcon)]) { Themed { Glyph.small(.inbox).foregroundStyle($0.color(\.ink)) } },
            variant("tiny", ["size": PartsSheet.points(SheetValues.tinyIcon)]) { Themed { Glyph.tiny(.inbox).foregroundStyle($0.color(\.ink)) } }
        ])
    }

    private var symbolButton: Part {
        Part(name: "SymbolButton", group: "buttons", variants: [
            variant("rest", ["ringed": "true"]) { SymbolButton(help: Icon.archive.rawValue, glyph: .archive, action: {}) },
            variant("selected", ["selected": "true"]) { SymbolButton(help: Icon.archive.rawValue, glyph: .archive, selected: true, action: {}) },
            variant("disabled", ["disabled": "true"]) { SymbolButton(help: Icon.archive.rawValue, glyph: .archive, disabled: true, action: {}) },
            variant("plain", ["ringed": "false"]) { SymbolButton(help: Icon.archive.rawValue, glyph: .archive, ringed: false, action: {}) },
            variant("plate", ["plate": "well"]) { SymbolButton(help: Icon.archive.rawValue, glyph: .archive, plate: \.well, action: {}) },
            variant("signal", ["tone": "signal"]) { SymbolButton(help: Icon.trash.rawValue, glyph: .trash, tone: \.signal, action: {}) },
            variant("headTool", ["environment": "headTool"]) {
                SymbolButton(help: Icon.filter.rawValue, glyph: .filter, action: {}).environment(\.headTool, true)
            }
        ])
    }

    private var textButton: Part {
        let kinds: [(String, TextButtonKind, KeyPath<Colors, ColorValue>)] = [
            ("accent", .accent, \.lane), ("neutral", .neutral, \.lane), ("signal", .signal, \.lane), ("plain", .plain, \.lane),
            ("quiet", .quiet, \.lane), ("sheet", .sheet, \.sheet), ("inverse", .inverse, \.inverse)
        ]
        let plain = kinds.map { name, kind, ground in
            variant(name, ["kind": name], ground: ground) { TextButton(label: text(sample.button), kind: kind, action: {}) }
        }
        return Part(name: "TextButton", group: "buttons", variants: plain + [
            variant("compact", ["size": "compact"]) { TextButton(label: text(sample.button), size: .compact, action: {}) },
            variant("disabled", ["kind": "accent", "disabled": "true"]) {
                TextButton(label: text(sample.button), kind: .accent, disabled: true, action: {})
            },
            variant("glyph", ["kind": "accent", "glyph": "send"]) {
                TextButton(label: text(sample.action), kind: .accent, action: {}) { Glyph(.send) }
            },
            variant("truncates", ["truncates": "true"], width: lane / 2) {
                TextButton(label: text(sample.longLabel), truncates: true, action: {})
            }
        ])
    }

    private var pillButton: Part {
        Part(name: "PillButton", group: "buttons", variants: [
            variant("rest", ["label": sample.choice]) {
                Themed { appearance in
                    PillButton(action: {}) {
                        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                            text(sample.choice).designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                            Glyph.small(.chevron).foregroundStyle(appearance.color(\.inkTertiary))
                        }
                    }
                }
            }
        ])
    }

    private var choiceButton: Part {
        Part(name: "ChoiceButton", group: "buttons", variants: [
            variant("rest", ["label": sample.choice]) { ChoiceButton(label: text(sample.choice), entries: { [] }) },
            variant("long", ["label": "long"], width: lane / 2) { ChoiceButton(label: text(sample.longLabel), entries: { [] }) }
        ])
    }

    private var inputField: Part {
        Part(name: "InputField", group: "fields", variants: [
            variant("empty", ["text": "", "placeholder": sample.placeholder], width: lane) {
                InputField(text: .constant(""), placeholder: text(sample.placeholder), labelKey: "mail.search.label")
            },
            variant("filled", ["text": sample.query], width: lane) {
                InputField(text: .constant(sample.query), placeholder: text(sample.placeholder), labelKey: "mail.search.label")
            },
            variant("secret", ["secret": "true"], width: lane) {
                InputField(text: .constant(sample.secret), placeholder: nil, labelKey: "mail.search.label", secret: true)
            },
            variant("trailing", ["trailing": "TextButton quiet compact"], width: lane) {
                InputField(text: .constant(sample.query), placeholder: text(sample.placeholder), labelKey: "mail.search.label") {
                    TextButton(label: text(sample.row(0)), kind: .quiet, size: .compact, truncates: true, action: {})
                }
            }
        ])
    }

    private var valueField: Part {
        Part(name: "ValueField", group: "fields", variants: [
            variant("filled", ["text": sample.fieldValue], width: lane / 2) { ValueField(text: .constant(sample.fieldValue), labelKey: "mail.search.label") },
            variant("prompt", ["text": "", "prompt": sample.fieldValue], width: lane / 2) {
                ValueField(text: .constant(""), labelKey: "mail.search.label", prompt: text(sample.fieldValue))
            }
        ])
    }

    private var toggleSwitch: Part {
        Part(name: "ToggleSwitch", group: "fields", variants: [
            variant("off", ["isOn": "false"]) { ToggleSwitch(isOn: .constant(false), labelKey: "mail.search.label") },
            variant("on", ["isOn": "true"]) { ToggleSwitch(isOn: .constant(true), labelKey: "mail.search.label") }
        ])
    }

    private var sliderField: Part {
        let slider = sample.slider
        let value = text(Format.number(Int(slider.value)) + slider.unit)
        return Part(name: "SliderField", group: "fields", variants: [
            variant("rest", ["label": slider.label, "value": Format.number(Int(slider.value))], width: lane) {
                SliderField(label: text(slider.label), value: value, amount: .constant(slider.value), range: slider.low...slider.high, step: slider.step)
            },
            variant("disabled", ["enabled": "false"], width: lane) {
                SliderField(label: text(slider.label), value: value, amount: .constant(slider.value), range: slider.low...slider.high, step: slider.step,
                            enabled: false)
            }
        ])
    }

    private var swatches: Part {
        let ladder: [KeyPath<Colors, ColorValue>] = [\.sheet, \.sheetWell, \.sheetLine, \.sheetLineStrong, \.handle]
        let names = sample.swatches.map { text($0) }
        return Part(name: "Swatches", group: "fields", variants: [
            variant("rest", ["selected": sample.swatches[1]]) {
                SwatchSample(ladder: ladder, names: names, selected: 1)
            }
        ])
    }

    private var segmentedControl: Part {
        let options = sample.options.enumerated().map { SegmentOption(id: $0.offset, label: text($0.element)) }
        return Part(name: "SegmentedControl", group: "fields", variants: [
            variant("first", ["selection": "0"]) { SegmentedControl(options: options, selection: .constant(0)) },
            variant("second", ["selection": "1"]) { SegmentedControl(options: options, selection: .constant(1)) }
        ])
    }

    private var fieldRow: Part {
        Part(name: "FieldRow", group: "fields", variants: [
            variant("value", ["trailing": "Text"], width: lane) {
                FieldRow(label: text(sample.fieldLabel)) { text(sample.fieldValue).designText(size: Tokens.TextSize.body) }
            },
            variant("sub", ["sub": sample.fieldSub, "trailing": "ToggleSwitch"], width: lane) {
                FieldRow(label: text(sample.toggleLabel), sub: text(sample.fieldSub)) { ToggleSwitch(isOn: .constant(true), labelKey: "mail.search.label") }
            },
            variant("choice", ["trailing": "ChoiceButton"], width: lane) {
                FieldRow(label: text(sample.fieldLabel)) { ChoiceButton(label: text(sample.choice), entries: { [] }) }
            },
            variant("field", ["trailing": "ValueField"], width: lane) {
                FieldRow(label: text(sample.fieldLabel)) { ValueField(text: .constant(sample.fieldValue), labelKey: "mail.search.label") }
            },
            variant("labelWidth", ["labelWidth": PartsSheet.points(Tokens.Size.fieldLabelWidth)], width: lane) {
                FieldRow(label: text(sample.fieldLabel), labelWidth: Tokens.Size.fieldLabelWidth) {
                    ValueField(text: .constant(sample.fieldValue), labelKey: "mail.search.label")
                }
            },
            variant("noLine", ["line": "false"], width: lane) {
                FieldRow(label: text(sample.fieldLabel), line: false) { text(sample.fieldValue).designText(size: Tokens.TextSize.body) }
            },
            variant("long", ["label": "long"], width: lane) {
                FieldRow(label: text(sample.longLabel)) { ChoiceButton(label: text(sample.choice), entries: { [] }) }
            },
            variant("confirm", ["trailing": "ConfirmPill"], width: lane) {
                FieldRow(label: text(sample.fieldLabel)) {
                    ConfirmPill(label: text(sample.yes), question: text(sample.question), yes: text(sample.yes), no: text(sample.no),
                                holdHint: text(sample.hold), onYes: {})
                }
            }
        ])
    }

    private var confirmPill: Part {
        Part(name: "ConfirmPill", group: "buttons", variants: [
            variant("rest", ["label": sample.yes, "glyph": "trash"]) {
                ConfirmPill(label: text(sample.yes), question: text(sample.question), yes: text(sample.yes), no: text(sample.no), holdHint: text(sample.hold),
                            onYes: {}) { Glyph(.trash) }
            },
            variant("ask", ["startsAsking": "true"]) {
                ConfirmPill(label: text(sample.yes), question: text(sample.question), yes: text(sample.yes), no: text(sample.no), holdHint: text(sample.hold),
                            startsAsking: true, onYes: {})
            }
        ])
    }

    private var foldingActions: Part {
        let actions = sample.menu.enumerated().map { index, label in
            FoldingAction(id: label, label: text(label), kind: index == 0 ? .accent : .neutral, disabled: index == 2, action: {})
        }
        return Part(name: "FoldingActions", group: "buttons", variants: [
            variant("wide", ["actions": String(actions.count), "disabled": "third"], width: lane * 2) {
                FoldingActions(actions: actions, moreHelp: sample.action)
            },
            variant("folded", ["actions": String(actions.count), "fits": "partly, rest in more"], width: lane) {
                FoldingActions(actions: actions, moreHelp: sample.action)
            }
        ])
    }

    private var statTile: Part {
        Part(name: "StatTile", group: "fields", variants: [
            variant("rest", ["value": sample.count, "symbol": "Glyph inbox"], width: lane / 2) {
                StatTile(value: text(sample.count), label: text(sample.statLabel)) { Glyph(.inbox) }
            },
            variant("long", ["label": "long"], width: lane / 2) {
                StatTile(value: text(sample.fileSize), label: text(sample.longLabel)) { Glyph(.folder) }
            }
        ])
    }

    private var chip: Part {
        Part(name: "Chip", group: "fields", variants: [
            variant("rest", ["name": sample.address]) {
                Chip(name: sample.address, removeKey: "mail.search.label", onRemove: {}) { Glyph.tiny(.close) }
            }
        ])
    }

    private var attachmentChip: Part {
        Part(name: "AttachmentChip", group: "fields", variants: [
            variant("rest", ["size": sample.fileSize]) { AttachmentChip(name: sample.file, size: sample.fileSize) { Glyph.small(.attach) } },
            variant("removable", ["remove": "true"]) {
                AttachmentChip(name: sample.file, size: sample.fileSize, removeKey: "mail.search.label", onRemove: {}) { Glyph.small(.attach) } removeGlyph: {
                    Glyph.tiny(.close)
                }
            },
            variant("inverted", ["inverted": "true"], ground: \.inverse) {
                AttachmentChip(name: sample.file, size: sample.fileSize, inverted: true) { Glyph.small(.attach) }
            }
        ])
    }

    private var disclosure: Part {
        Part(name: "Disclosure", group: "buttons", variants: [
            variant("closed", ["open": "false"]) { Disclosure(open: false, help: sample.section) { text(sample.section) } action: {} },
            variant("open", ["open": "true"]) { Disclosure(open: true, help: sample.section) { text(sample.section) } action: {} }
        ])
    }

    private var mentionChip: Part {
        Part(name: "MentionChip", group: "marks", variants: [
            variant("rest", ["glyph": "folder"]) { MentionChip(glyph: .folder, name: sample.mention) },
            variant("removable", ["remove": "true"]) {
                MentionChip(glyph: .doc, name: sample.file, removeHelp: sample.selectionClear, onRemove: {})
            },
            variant("inverted", ["inverted": "true"], ground: \.inverse) {
                MentionChip(glyph: .envelope, name: sample.mention, inverted: true, removeHelp: sample.selectionClear, onRemove: {})
            }
        ])
    }

    private var stageChip: Part {
        Part(name: "StageChip", group: "marks", variants: [
            variant("rest", ["label": sample.stage]) { StageChip(label: text(sample.stage)) },
            variant("inverted", ["inverted": "true"]) { StageChip(label: text(sample.stage), inverted: true) },
            variant("signal", ["signal": "true"]) { StageChip(label: text(sample.stage), signal: true) }
        ])
    }

    private var connectionStatus: Part {
        let states: [ConnectionState] = [.connected, .connecting, .working, .notConnected, .failed, .unreadable]
        let plain = states.enumerated().map { index, state in
            variant(String(describing: state), ["state": String(describing: state)]) {
                ConnectionStatus(state: state, label: text(sample.connections[index]))
            }
        }
        return Part(name: "ConnectionStatus", group: "notices", variants: plain + [
            variant("invertedConnected", ["state": "connected", "inverted": "true"], ground: \.inverse) {
                ConnectionStatus(state: .connected, label: text(sample.connections[0]), inverted: true)
            }
        ])
    }

    private var spinner: Part {
        Part(name: "Spinner", group: "notices", variants: [
            variant("rest", ["side": PartsSheet.points(Tokens.Size.symbolSize)]) { Spinner() },
            variant("track", ["side": PartsSheet.points(Tokens.Spacing.step12), "track": "lineStrong"]) {
                Spinner(side: Tokens.Spacing.step12, arc: SheetValues.confirmSpinnerArc, stroke: Tokens.Size.spinnerStroke, track: \.lineStrong)
            }
        ])
    }

    private var agentPill: Part {
        Part(name: "AgentPill", group: "notices", variants: [
            variant("running", ["label": sample.working]) { AgentPill(label: text(sample.working)) },
            variant("paused", ["paused": "true"]) { AgentPill(label: text(sample.working), paused: true) },
            variant("withShimmer", ["text": "TextShimmer"]) {
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    AgentPill(label: text(sample.working))
                    TextShimmer(text: text(sample.working))
                }
            }
        ])
    }

    private var textShimmer: Part {
        Part(name: "TextShimmer", group: "notices", variants: [
            variant("lane", ["ink": "lane"]) { TextShimmer(text: text(sample.working)) },
            variant("inverted", ["ink": "inverse"], ground: \.inverse) { TextShimmer(text: text(sample.working), ink: .inverse) }
        ])
    }

    private var toastView: Part {
        Part(name: "ToastView", group: "notices", variants: [
            variant("rest", ["message": sample.toast]) { ToastView(message: text(sample.toast), onDismiss: {}) },
            variant("undo", ["undo": sample.undo]) { ToastView(message: text(sample.toast), undoLabel: text(sample.undo), onUndo: {}, onDismiss: {}) },
            variant("failed", ["failed": "true"]) { ToastView(message: text(sample.noticeTitle), failed: true, onDismiss: {}) }
        ])
    }

    private var selectionBar: Part {
        let actions = sample.selectionActions.enumerated().map { index, label in
            SelectionBarAction(id: String(index), label: text(label), perform: { _ in })
        }
        let held = sample.selectionActions.enumerated().map { index, label in
            SelectionBarAction(id: String(index), label: text(label), disabled: index == 0, perform: { _ in })
        }
        return Part(name: "SelectionBar", group: "notices", variants: [
            variant("rest", ["count": sample.selection], width: lane) {
                SelectionBar(count: text(sample.selection), actions: actions, clear: text(sample.selectionClear), onClear: {})
            },
            variant("one", ["count": sample.selectionOne], width: lane) {
                SelectionBar(count: text(sample.selectionOne), actions: actions, clear: text(sample.selectionClear), onClear: {})
            },
            variant("disabled", ["disabled": sample.selectionActions.first ?? ""], width: lane) {
                SelectionBar(count: text(sample.selection), actions: held, clear: text(sample.selectionClear), onClear: {})
            },
            variant("bare", ["actions": "0"], width: lane) {
                SelectionBar(count: text(sample.selection), actions: [], clear: text(sample.selectionClear), onClear: {})
            }
        ])
    }

    private var blockNotice: Part {
        let kinds: [NoticeKind] = [.failure, .success, .warning]
        let titles = [sample.noticeTitle, sample.successTitle, sample.warningTitle]
        let plain = kinds.enumerated().map { index, kind in
            variant(String(describing: kind), ["kind": String(describing: kind)], width: lane) { BlockNotice(kind: kind, title: text(titles[index])) }
        }
        return Part(name: "BlockNotice", group: "notices", variants: plain + [
            variant("text", ["kind": "failure", "text": "yes"], width: lane) {
                BlockNotice(kind: .failure, title: text(sample.noticeTitle), text: text(sample.noticeText))
            },
            variant("actions", ["kind": "failure", "actions": "TextButton"], width: lane) {
                BlockNotice(kind: .failure, title: text(sample.noticeTitle), text: text(sample.noticeText)) {
                    TextButton(label: text(sample.button), size: .compact, action: {})
                }
            },
            variant("inverted", ["kind": "warning", "inverted": "true", "actions": "TextButton"], width: lane, ground: \.inverse) {
                BlockNotice(kind: .warning, title: text(sample.warningTitle), inverted: true) {
                    TextButton(label: text(sample.button), kind: .inverse, size: .compact, action: {})
                }
            }
        ])
    }

    private var notice: Part {
        Part(name: "Notice", group: "notices", variants: [
            variant("onSheet", ["onSheet": "true", "kind": "warning"], width: lane, ground: \.sheet) {
                Notice(kind: .warning, title: text(sample.warningTitle), text: text(sample.noticeText), onSheet: true) { Glyph(.alert) } actions: { EmptyView() }
            }
        ])
    }

    private var contentPlaceholder: Part {
        let kinds: [ContentPlaceholder<Glyph, EmptyView>.Kind] = [.loading, .permissionRequired, .failed, .noResults, .empty]
        let glyphs: [Icon] = [.clock, .lock, .alert, .search, .inbox]
        let height = Raster.head * Double(sample.rasterRows) / 2
        return Part(name: "ContentPlaceholder", group: "notices", variants: kinds.enumerated().map { index, kind in
            variant(String(describing: kind), ["kind": String(describing: kind)], width: lane, height: height) {
                ContentPlaceholder(kind: kind, title: text(sample.placeholderTitle), text: text(sample.placeholderText)) { Glyph(glyphs[index]) } action: {
                    EmptyView()
                }
            }
        })
    }
}

private struct SwatchSample: View {
    @Environment(\.appearance) private var appearance
    let ladder: [KeyPath<Colors, ColorValue>]
    let names: [Text]
    let selected: Int

    var body: some View {
        Swatches(colors: ladder.map { appearance.color($0) }, names: names, selected: selected, choose: { _ in })
    }
}
