import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct ScanSheet: View {
    @Environment(\.appearance) private var appearance
    let items: [Item]
    let onClose: () -> Void

    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var model = ScanModel()
    @State private var manual = ""
    @State private var payload: String?
    @State private var match: ScanMatch?

    var body: some View {
        DialogSheet(title: appearance.text("stash.scan.title"), close: .done, onClose: onClose) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
                camera
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    InputField(text: $manual, placeholder: appearance.text("stash.field.code"), labelKey: "stash.field.code")
                        .onSubmit(lookupManual)
                    TextButton(label: appearance.text("stash.scan.lookup"), kind: .neutral, action: lookupManual)
                        .disabled(manual.trimmingCharacters(in: .whitespaces).isEmpty)
                    TextButton(label: appearance.text("stash.scan.openImage"), kind: .neutral, action: openImage)
                }
                result
            }
        }
        .task { await model.begin() }
        .onDisappear { model.end() }
        .onChange(of: model.code) { _, new in
            if let new { handle(new.payload) }
        }
    }

    @ViewBuilder
    private var camera: some View {
        ZStack {
            appearance.color(\.well)
            switch model.phase {
            case .checking:
                ProgressView().controlSize(.small)
            case .running:
                CameraPreview(session: model.camera.session)
            case .denied:
                VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    appearance.text("stash.scan.denied").designText(size: Tokens.TextSize.body)
                    TextButton(label: appearance.text("stash.scan.settings"), kind: .neutral) {
                        if let url = CameraController.privacySettings { NSWorkspace.shared.open(url) }
                    }
                }
                .padding(CGFloat(Tokens.Spacing.step16))
            case .unavailable:
                appearance.text("stash.scan.noCamera").designText(\.inkTertiary, size: Tokens.TextSize.body)
                    .multilineTextAlignment(.center)
                    .padding(CGFloat(Tokens.Spacing.step16))
            }
        }
        .aspectRatio(CGFloat(Tokens.Ratio.video), contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card)))
    }

    @ViewBuilder
    private var result: some View {
        if let payload, let match {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
                Text(verbatim: payload).designText(\.inkTertiary, size: Tokens.TextSize.small, weight: .medium).textSelection(.enabled).lineLimit(2)
                switch match {
                case .item(let position):
                    TextButton(label: Text(verbatim: appearance.format("stash.scan.open", String(position))), kind: .accent) { open(position) }
                case .ambiguous(let positions):
                    appearance.text("stash.scan.ambiguous").designText(size: Tokens.TextSize.body)
                    ForEach(positions, id: \.self) { position in
                        TextButton(label: Text(verbatim: appearance.format("stash.scan.pick", String(position), items.first { $0.position == position }?.name ?? "")),
                                   kind: .neutral) { open(position) }
                    }
                case .unknown:
                    appearance.text("stash.scan.unknown").designText(size: Tokens.TextSize.body)
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        TextButton(label: appearance.text("stash.scan.create"), kind: .accent) { create(payload) }
                        TextButton(label: appearance.text("stash.scan.web"), kind: .neutral) { webSearch(payload) }
                    }
                }
                TextButton(label: appearance.text("stash.scan.again"), kind: .quiet) { clear() }
            }
        }
    }

    private func lookupManual() {
        let text = manual.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        handle(text)
    }

    private func handle(_ text: String) {
        let found = ScanResolver.resolve(text, items: items)
        payload = text
        match = found
        switch found {
        case .item(let position):
            app.trace("scan.code", code: "found")
            open(position)
        case .ambiguous: app.trace("scan.code", code: "ambiguous")
        case .unknown: app.trace("scan.code", code: "unknown")
        }
    }

    private func open(_ position: Int) {
        app.search = ""
        app.workspace = .items(.all)
        app.select(position)
        app.detailTab = .master
        app.notify(Phrase("stash.scan.found", String(position)))
        onClose()
    }

    private func create(_ code: String) {
        ItemStore.addScanned(code: code, items: items, name: appearance.string("stash.item.new"), context: context, app: app)
        onClose()
    }

    private func webSearch(_ code: String) {
        app.trace("scan.web")
        if let url = ScanResolver.searchURL(for: code) { NSWorkspace.shared.open(url) }
    }

    private func clear() {
        payload = nil
        match = nil
        manual = ""
        model.again()
    }

    private func openImage() {
        let panel = NSOpenPanel()
        panel.title = appearance.string("stash.scan.imageTitle")
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff]
        guard panel.runModal() == .OK, let url = panel.url,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return }
        do {
            guard let code = try BarcodeScan.decode(image).first else {
                app.alert = AlertMessage(title: Phrase("stash.scan.noCode.title"), text: Phrase("stash.scan.noCode.text"))
                return
            }
            handle(code.payload)
        } catch {
            app.fail(error, title: Phrase("stash.scan.imageUnreadable"))
        }
    }
}
