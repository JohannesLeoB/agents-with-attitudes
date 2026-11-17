import Chrome
import Core
import Design
import Hub
import Stash
import SwiftUI

struct GaitBlock: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.narrowCard) private var narrow
    let state: SettingsState
    let area: String
    let shelf: StashShelf

    private var gait: Gait { state.gait(area) }

    var body: some View {
        let gait = gait
        let preset = GaitEngine.preset(of: gait)
        BlockHead(key: "settings.gait.head")
        SettingsRow(label: appearance.text("settings.gait.preset")) {
            ChoiceButton(label: appearance.text(Self.key(preset))) {
                var entries: [MenuEntry] = GaitPreset.allCases.map { option in
                    .row(MenuItem(id: option.rawValue, label: appearance.text(Self.key(option)), check: check(option == preset)) {
                        store(GaitEngine.gait(for: option))
                    })
                }
                if preset == nil {
                    entries.append(.row(MenuItem(id: "own", label: appearance.text(Self.key(nil)), check: check(true)) {}))
                }
                return entries
            }
        }
        SettingsRow(label: appearance.text("settings.gait.tempo")) {
            if narrow {
                ChoiceButton(label: appearance.text(Self.key(gait.tempo))) {
                    GaitTempo.allCases.map { option in
                        .row(MenuItem(id: option.rawValue, label: appearance.text(Self.key(option)), check: check(option == gait.tempo)) {
                            change { $0.tempo = option }
                        })
                    }
                }
            } else {
                SegmentedControl(options: GaitTempo.allCases.map { SegmentOption(id: $0, label: appearance.text(Self.key($0))) },
                                 selection: Binding(get: { gait.tempo }, set: { tempo in change { $0.tempo = tempo } }))
            }
        }
        SettingsRow(label: appearance.text("settings.gait.motion")) {
            ChoiceButton(label: appearance.text(Self.key(gait.motion))) {
                GaitMotion.allCases.map { option in
                    .row(MenuItem(id: option.rawValue, label: appearance.text(Self.key(option)), check: check(option == gait.motion)) {
                        change { $0.motion = option }
                    })
                }
            }
        }
        SettingsRow(label: appearance.text("settings.gait.drag"), sub: appearance.text("settings.gait.drag.sub")) {
            ToggleSwitch(isOn: .constant(true), labelKey: "settings.gait.drag")
                .disabled(true)
                .opacity(Tokens.Opacity.disabled)
        }
        toggle("settings.gait.autoLane", \.autoLane)
        toggle("settings.gait.doubleClickStep", \.doubleClickStep)
        toggle("settings.gait.blobShake", \.blobShake)
        toggle("settings.gait.gallery", \.gallery)
        toggle("settings.gait.suggestions", \.suggestions, line: false)
        BlockNote(text: appearance.text("settings.gait.note"))
    }

    private func toggle(_ key: String, _ path: WritableKeyPath<Gait, Bool>, line: Bool = true) -> some View {
        SettingsRow(label: appearance.text(key), line: line) {
            ToggleSwitch(isOn: Binding(get: { gait[keyPath: path] }, set: { on in change { $0[keyPath: path] = on } }), labelKey: key)
        }
    }

    private func check(_ on: Bool) -> Text? {
        on ? appearance.text(SettingsKeys.menuCheck) : nil
    }

    private func change(_ edit: (inout Gait) -> Void) {
        var next = gait
        edit(&next)
        next.drag = true
        store(next)
    }

    private func store(_ next: Gait) {
        guard next != gait else { return }
        state.setGait(next, for: area)
        shelf.use(gait: next)
    }

    static func key(_ preset: GaitPreset?) -> String {
        "settings.gait.preset." + (preset?.rawValue ?? "own")
    }

    static func key(_ tempo: GaitTempo) -> String { "settings.gait.tempo." + tempo.rawValue }

    static func key(_ motion: GaitMotion) -> String { "settings.gait.motion." + motion.rawValue }
}
