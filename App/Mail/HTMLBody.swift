import AppKit
import Chrome
import Core
import Design
import Mail
import PDFKit
import QuickLookUI
import SwiftUI
import UniformTypeIdentifiers
import WebKit

final class MessageWebView: WKWebView {
    var onWidthChange: (() -> Void)?
    private var lastWidth: CGFloat = 0

    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        guard abs(newSize.width - lastWidth) > 1, newSize.width > 0 else { return }
        lastWidth = newSize.width
        onWidthChange?()
    }
}

struct HTMLBody: View {
    @Environment(\.appearance) private var appearance
    let inbox: InboxState
    let card: OpenMessage
    let html: String
    let inlineImages: [String: String]
    let allowRemote: Bool
    @State private var height = Tokens.TextStyle.mailBody.lineHeight

    private var theme: HTMLTheme {
        let colors = Colors.light
        return HTMLTheme(text: colors.sheetInk, secondary: colors.sheetInkTertiary, line: colors.sheetLine, background: colors.sheet,
                         fontSize: Tokens.TextStyle.mailBody.size, lineHeight: Tokens.TextStyle.mailBody.lineHeight / Tokens.TextStyle.mailBody.size, quoteBar: Tokens.Size.quoteBarWidth,
                         quoteGap: Tokens.Spacing.step12, tileWell: colors.sheetWell, tileInk: colors.mark, tileTextSize: Tokens.TextSize.small,
                         tileStripe: Tokens.Size.imageTileStripe, tileRatio: Tokens.Ratio.imageTile, tileRadius: Tokens.Radius.notice,
                         tileGap: Tokens.Spacing.step8)
    }

    private var shown: String {
        allowRemote ? html : HTMLEngine.blockingImages(html, label: appearance.string("mail.image.blocked"))
    }

    var body: some View {
        WebBody(
            document: HTMLEngine.document(shown, theme: theme, locale: appearance.locale),
            inlineImages: inlineImages,
            allowRemote: allowRemote,
            load: { [inbox, id = card.id] attachment in await inbox.attachmentData(id, attachmentID: attachment) },
            compose: { [inbox] reference in _ = inbox.composeLink(reference) },
            height: $height
        )
        .frame(height: CGFloat(height))
        .frame(maxWidth: .infinity)
    }
}

struct WebBody: NSViewRepresentable {
    let document: String
    let inlineImages: [String: String]
    let allowRemote: Bool
    let load: @MainActor (String) async -> Data?
    let compose: @MainActor (String) -> Void
    @Binding var height: Double

    private static let transparentKey = "drawsBackground"

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        config.websiteDataStore = .nonPersistent()
        config.setURLSchemeHandler(context.coordinator, forURLScheme: HTMLEngine.inlineScheme)
        let view = MessageWebView(frame: .zero, configuration: config)
        view.onWidthChange = { [weak coordinator = context.coordinator] in coordinator?.measure() }
        view.navigationDelegate = context.coordinator
        view.setValue(false, forKey: Self.transparentKey)
        view.allowsMagnification = false
        context.coordinator.webView = view
        context.coordinator.apply(self)
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        context.coordinator.apply(self)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKURLSchemeHandler {
        var parent: WebBody
        weak var webView: WKWebView?
        private var shown: String?
        private var shownRemote: Bool?
        private var ruleList: WKContentRuleList?
        private var tasks: [ObjectIdentifier: Task<Void, Never>] = [:]
        private var pending: Task<Void, Never>?

        init(_ parent: WebBody) {
            self.parent = parent
            super.init()
        }

        func apply(_ next: WebBody) {
            parent = next
            guard let webView, shown != next.document || shownRemote != next.allowRemote else { return }
            shown = next.document
            shownRemote = next.allowRemote
            let controller = webView.configuration.userContentController
            controller.removeAllContentRuleLists()
            pending?.cancel()
            if next.allowRemote {
                webView.loadHTMLString(next.document, baseURL: nil)
                return
            }
            let blocked = next.document
            pending = Task { [weak self, weak webView] in
                let list = await self?.rules()
                guard self != nil, let webView, !Task.isCancelled else { return }
                guard let list else {
                    webView.loadHTMLString("<pre style=\"white-space: pre-wrap; font: -apple-system-body\">"
                                           + HTMLText.escaped(HTMLEngine.plain(blocked)) + "</pre>", baseURL: nil)
                    return
                }
                webView.configuration.userContentController.add(list)
                webView.loadHTMLString(blocked, baseURL: nil)
            }
        }

        private func rules() async -> WKContentRuleList? {
            if let ruleList { return ruleList }
            do {
                let list = try await WKContentRuleListStore.default().compileContentRuleList(
                    forIdentifier: HTMLEngine.ruleListID, encodedContentRuleList: HTMLEngine.blockRemoteRules)
                ruleList = list
                return list
            } catch {
                Log.failure("MailRuleListUncompiled", detail: String(describing: error))
                return nil
            }
        }

        func measure() {
            guard let webView else { return }
            webView.evaluateJavaScript(HTMLEngine.measureScript) { [weak self] value, _ in
                MainActor.assumeIsolated {
                    guard let self, let number = value as? NSNumber else { return }
                    let next = number.doubleValue
                    if abs(self.parent.height - next) > 1 { self.parent.height = next }
                }
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            measure()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            let url = navigationAction.request.url
            let verdict = HTMLEngine.navigation(
                scheme: url?.scheme,
                linkActivated: navigationAction.navigationType == .linkActivated,
                mainFrame: navigationAction.targetFrame?.isMainFrame != false)
            if verdict == .open, let url { NSWorkspace.shared.open(url) }
            if verdict == .compose, let url { parent.compose(url.absoluteString) }
            decisionHandler(verdict == .allow ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
            guard let url = urlSchemeTask.request.url,
                  let source = HTMLEngine.inlineSource(url.absoluteString, in: parent.inlineImages) else {
                urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
                return
            }
            switch source {
            case .embedded(let data, let mime):
                finish(urlSchemeTask, url: url, data: data, mime: mime)
            case .attachment(let id):
                let key = ObjectIdentifier(urlSchemeTask)
                let loader = parent.load
                tasks[key] = Task { [weak self] in
                    let data = await loader(id)
                    guard let self, self.tasks[key] != nil else { return }
                    self.tasks[key] = nil
                    guard let data else {
                        urlSchemeTask.didFailWithError(URLError(.resourceUnavailable))
                        return
                    }
                    self.finish(urlSchemeTask, url: url, data: data, mime: HTMLEngine.mimeType(of: data))
                }
            }
        }

        func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
            let key = ObjectIdentifier(urlSchemeTask)
            tasks[key]?.cancel()
            tasks[key] = nil
        }

        private func finish(_ task: any WKURLSchemeTask, url: URL, data: Data, mime: String) {
            task.didReceive(URLResponse(url: url, mimeType: mime, expectedContentLength: data.count, textEncodingName: nil))
            task.didReceive(data)
            task.didFinish()
            measure()
        }
    }
}
