import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct StashAlerts: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(StashState.self) private var app

    func body(content: Content) -> some View {
        content
            .alert(app.alert.map { appearance.say($0.title) } ?? "", isPresented: Binding(get: { app.alert != nil }, set: { if !$0 { app.alert = nil } }),
                   presenting: app.alert) { _ in
                Button(appearance.string("stash.alert.ok")) {}
            } message: { shown in
                Text(verbatim: appearance.say(shown.text))
            }
    }
}
