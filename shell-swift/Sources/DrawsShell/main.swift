import AppKit
import WebKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let dist = root.appending(path: "web/dist")
let out = root.appending(path: "out")
let works = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/alfa_os/Draws/Arbeiten")

final class Scheme: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        do {
            let (data, type) = try answer(url)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": type, "Access-Control-Allow-Origin": "*"])!
            task.didReceive(response)
            task.didReceive(data)
            task.didFinish()
        } catch {
            task.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

    func answer(_ url: URL) throws -> (Data, String) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let query = { (name: String) in items.first { $0.name == name }?.value ?? "" }
        if url.host == "app" {
            let file = dist.appending(path: url.path == "/" ? "index.html" : String(url.path.dropFirst()))
            return (try Data(contentsOf: file), type(file))
        }
        switch url.path {
        case "/works":
            let files = try FileManager.default.contentsOfDirectory(at: works, includingPropertiesForKeys: [.contentModificationDateKey])
                .filter { $0.pathExtension == "json" }
            let list = files.map { file -> [String: Any] in
                let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                return ["name": file.deletingPathExtension().lastPathComponent, "modified": date.timeIntervalSince1970 * 1000]
            }.sorted { ($0["modified"] as! Double) > ($1["modified"] as! Double) }
            return (try JSONSerialization.data(withJSONObject: list), "application/json")
        case "/work":
            return (try Data(contentsOf: works.appending(path: query("name") + ".json")), "application/json")
        case "/file":
            let file = URL(fileURLWithPath: query("path"))
            return (try Data(contentsOf: file), type(file))
        default:
            throw URLError(.fileDoesNotExist)
        }
    }

    func type(_ file: URL) -> String {
        switch file.pathExtension.lowercased() {
        case "html": "text/html"
        case "js": "text/javascript"
        case "css": "text/css"
        case "json": "application/json"
        case "jpg", "jpeg": "image/jpeg"
        case "png": "image/png"
        default: "application/octet-stream"
        }
    }
}

final class Printer: NSObject, WKScriptMessageHandlerWithReply {
    weak var view: WKWebView?

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
        guard let view, let window = view.window else { return replyHandler(nil, "kein Fenster") }
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let file = out.appending(path: "\(message.body as? String ?? "Plan") (WebKit).pdf")
        let info = NSPrintInfo()
        let millimetre = 72 / 25.4
        info.paperSize = NSSize(width: 420 * millimetre, height: 297 * millimetre)
        info.orientation = .landscape
        info.topMargin = 0; info.bottomMargin = 0; info.leftMargin = 0; info.rightMargin = 0
        info.horizontalPagination = .fit
        info.verticalPagination = .fit
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = file
        let operation = view.printOperation(with: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        operation.view?.frame = view.bounds
        operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        replyHandler(file.path, nil)
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow?
    var watch: NSKeyValueObservation?
    let measure = ProcessInfo.processInfo.environment["ALFA_MEASURE"] != nil
    let started = Double(ProcessInfo.processInfo.environment["ALFA_T0"] ?? "") ?? Date().timeIntervalSince1970 * 1000
    let scheme = Scheme()
    let printer = Printer()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(scheme, forURLScheme: "alfa")
        configuration.userContentController.addScriptMessageHandler(printer, contentWorld: .page, name: "pdf")
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isInspectable = true
        printer.view = view
        let window = NSWindow(contentRect: NSRect(x: measure ? -20000 : 0, y: measure ? -20000 : 0, width: 1280, height: 820),
                              styleMask: measure ? [.borderless] : [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "alfa draws WebKit"
        window.contentView = view
        self.window = window
        if measure {
            window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
            window.orderFrontRegardless()
            watch = view.observe(\.title, options: [.new]) { [weak self] view, _ in
                guard view.title == "drawn" else { return }
                Task { @MainActor in self?.snapshot(view) }
            }
        } else {
            window.center()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
        view.load(URLRequest(url: URL(string: "alfa://app/index.html" + (ProcessInfo.processInfo.environment["ALFA_VIEW"].map { "#" + $0 } ?? ""))!))
    }

    func snapshot(_ view: WKWebView) {
        let drawn = Date().timeIntervalSince1970 * 1000 - started
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.shoot(view, drawn: drawn) }
    }

    func shoot(_ view: WKWebView, drawn: Double) {
        view.takeSnapshot(with: nil) { image, _ in
            if let image, let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: out.appending(path: "webkit.png"))
            }
            let json = "{\"drawnMs\": \(Int(drawn)), \"pid\": \(ProcessInfo.processInfo.processIdentifier)}"
            try? json.write(to: out.appending(path: "webkit.json"), atomically: true, encoding: .utf8)
            view.evaluateJavaScript("window.webkit.messageHandlers.pdf.postMessage('Plan')") { _, _ in }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
