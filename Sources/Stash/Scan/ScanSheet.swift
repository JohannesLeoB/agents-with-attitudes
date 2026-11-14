import AppKit
@preconcurrency import AVFoundation
import SwiftData
import SwiftUI

private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

@MainActor
@Observable
private final class ScanModel {
    enum Phase { case checking, running, denied, unavailable }

    var phase: Phase = .checking
    var code: ScannedCode?
    let camera = CameraController()

    func begin() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted { run() } else { phase = .denied }
        default:
            phase = .denied
        }
    }

    private func run() {
        camera.onCode = { [weak self] code in
            Task { @MainActor in self?.code = code }
        }
        do {
            try camera.start()
            phase = .running
        } catch {
            phase = .unavailable
        }
    }

    func again() {
        code = nil
        camera.resume()
    }

    func end() {
        camera.onCode = nil
        camera.stop()
    }
}

struct ScanSheet: View {
    let items: [Item]
    let onClose: () -> Void

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var model = ScanModel()
    @State private var manual = ""
    @State private var payload: String?
    @State private var recognizing = false

    private var match: ScanMatch? { payload.map { ScanResolver.resolve($0, items: items) } }

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            HStack {
                Text("Scannen").font(.alfaTitle).foregroundStyle(Tok.C.ink)
                Spacer(minLength: 0)
                AlfaIconButton(symbol: "xmark", help: "Schließen") { onClose() }
            }
            camera
            HStack(spacing: Tok.Space.step8) {
                TextField("Code eingeben", text: $manual)
                    .alfaField()
                    .onSubmit(lookupManual)
                Button("Suchen", action: lookupManual).buttonStyle(.alfa(.secondary)).disabled(manual.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Bild öffnen …", action: openImage).buttonStyle(.alfa(.secondary))
            }
            if app.recognizer != nil {
                HStack(spacing: Tok.Space.step8) {
                    Button("Foto auswerten …") { recognize(code: payload) }
                        .buttonStyle(.alfa(.secondary)).disabled(recognizing)
                    if recognizing { ProgressView().controlSize(.small) }
                }
            }
            result
        }
        .padding(Tok.Space.step16)
        .frame(width: 440)
        .background(Tok.C.lane)
        .task { await model.begin() }
        .onDisappear { model.end() }
        .onChange(of: model.code) { _, new in
            if let new { handle(new.payload) }
        }
    }

    @ViewBuilder
    private var camera: some View {
        ZStack {
            Tok.C.well
            switch model.phase {
            case .checking:
                ProgressView().controlSize(.small)
            case .running:
                CameraPreview(session: model.camera.session)
            case .denied:
                VStack(spacing: Tok.Space.step8) {
                    Text("Kein Zugriff auf die Kamera.").font(.alfaBody).foregroundStyle(Tok.C.ink)
                    Button("Einstellungen öffnen") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }.buttonStyle(.alfa(.secondary))
                }.padding(Tok.Space.step16)
            case .unavailable:
                Text("Keine Kamera gefunden").font(.alfaBody).foregroundStyle(Tok.C.ink3)
                    .multilineTextAlignment(.center).padding(Tok.Space.step16)
            }
        }
        .frame(height: 240)
        .clipShape(RoundedRectangle(cornerRadius: Tok.Radius.card))
    }

    @ViewBuilder
    private var result: some View {
        if let payload, let match {
            VStack(alignment: .leading, spacing: Tok.Space.step8) {
                Text(payload).font(.alfaSmallMedium).foregroundStyle(Tok.C.ink3).textSelection(.enabled).lineLimit(2)
                switch match {
                case .item(let position):
                    Button("Pos \(position) öffnen") { open(position) }.buttonStyle(.alfa(.primary))
                case .ambiguous(let positions):
                    Text("Mehrere Artikel passen:").font(.alfaBody).foregroundStyle(Tok.C.ink)
                    ForEach(positions, id: \.self) { position in
                        Button("Pos \(position) · \(items.first { $0.position == position }?.name ?? "")") { open(position) }
                            .buttonStyle(.alfa(.secondary))
                    }
                case .unknown:
                    Text("Kein Artikel mit diesem Code.").font(.alfaBody).foregroundStyle(Tok.C.ink)
                    HStack(spacing: Tok.Space.step8) {
                        Button("Neuer Artikel mit diesem Code") { create(payload) }.buttonStyle(.alfa(.primary))
                        Button("Im Web suchen") { webSearch(payload) }.buttonStyle(.alfa(.secondary))
                        if app.recognizer != nil {
                            Button("Foto auswerten …") { recognize(code: payload) }.buttonStyle(.alfa(.secondary)).disabled(recognizing)
                        }
                    }
                }
                Button("Weiter scannen") { clear() }.buttonStyle(.alfa(.quiet))
            }
        }
    }

    private func lookupManual() {
        let text = manual.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        handle(text)
    }

    private func handle(_ text: String) {
        payload = text
        switch ScanResolver.resolve(text, items: items) {
        case .item: app.trace("scan.code", code: "found")
        case .ambiguous: app.trace("scan.code", code: "ambiguous")
        case .unknown: app.trace("scan.code", code: "unknown")
        }
        if case .item(let position) = ScanResolver.resolve(text, items: items) { open(position) }
    }

    private func open(_ position: Int) {
        app.search = ""
        app.workspace = .items(.all)
        app.select(position)
        app.detailTab = .master
        app.notify("Pos \(position) gefunden")
        onClose()
    }

    private func create(_ code: String) {
        ItemActions.addScanned(code: code, items: items, context: context, app: app)
        onClose()
    }

    private func webSearch(_ code: String) {
        app.trace("scan.web")
        if let url = ScanResolver.searchURL(for: code) { NSWorkspace.shared.open(url) }
    }

    private func recognize(code: String?) {
        guard let recognizer = app.recognizer else { return }
        let panel = NSOpenPanel()
        panel.title = "Foto des Artikels"
        panel.message = "Das Foto wird zur Auswertung an Claude gesendet."
        panel.prompt = "Auswerten"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        recognizing = true
        app.trace("scan.photo")
        let categories = MainCategory.allCases.map(\.rawValue)
        Task {
            do {
                let guess = try await recognizer(url, code, categories)
                ItemActions.addRecognized(guess, code: code, image: url, items: items, context: context, app: app)
                app.notify("Entwurf aus Foto angelegt. Bitte Angaben prüfen.")
                onClose()
            } catch {
                app.trace("scan.photo", code: "failed")
                app.alert = AlertMessage(title: "Auswertung nicht möglich", text: Self.message(for: error))
            }
            recognizing = false
        }
    }

    private static func message(for error: Error) -> String {
        let text = "\(error)"
        if text.contains("assistantOff") { return "Der Berater ist ausgeschaltet. Unter Einstellungen, Datenschutz wieder einschalten." }
        if text.contains("filesOff") { return "Dateien an den Berater sind ausgeschaltet. Unter Einstellungen, Datenschutz freigeben." }
        if text.contains("categoryOff") { return "Die Datenschutzgruppe Katalog & Kalkulation ist ausgeschaltet. Unter Einstellungen, Datenschutz freigeben." }
        if text.contains("unreadable)") || text.contains("blocked(") { return "Die Datenschutz-Einstellungen sind nicht lesbar. Es wird nichts gesendet." }
        if text.contains("notConnected") { return "Claude ist nicht verbunden. Schlüssel unter Einstellungen eintragen." }
        if text.contains("nothingRecognized") { return "Auf dem Foto wurde nichts Lesbares erkannt." }
        if text.contains("unreadableReply") { return "Die Antwort von Claude war nicht auswertbar." }
        if text.contains("httpError") || text.contains("rateLimited") || text.contains("overloaded") { return "Claude ist gerade nicht erreichbar oder hat die Anfrage abgelehnt. Später erneut versuchen." }
        return error.localizedDescription
    }

    private func clear() {
        payload = nil
        manual = ""
        model.again()
    }

    private func openImage() {
        let panel = NSOpenPanel()
        panel.title = "Bild mit Barcode oder QR-Code"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff]
        guard panel.runModal() == .OK, let url = panel.url,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return }
        do {
            guard let code = try BarcodeScan.decode(image).first else {
                app.alert = AlertMessage(title: "Kein Code erkannt", text: "Im Bild wurde kein Barcode oder QR-Code gefunden.")
                return
            }
            handle(code.payload)
        } catch {
            app.fail(error, title: "Bild nicht lesbar")
        }
    }
}
