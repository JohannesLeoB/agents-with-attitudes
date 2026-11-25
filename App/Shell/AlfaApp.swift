import AppKit
import Chrome
import Core
import Design
import QuickLookUI
import Shell
import SwiftUI

@main
struct AlfaApp: App {
    @State private var start: Result<AppSession, StartProblem>
    @NSApplicationDelegateAdaptor(QuitDelegate.self) private var quit

    init() {
        PartsSheet.runIfAsked()
        Acceptance.runIfAsked()
        AirtableCopy.runIfAsked()
        let moved = ContainerMoveStore.run()
        if !moved.failed.isEmpty { Log.failure("ContainerMoveFailed", detail: moved.failed.joined(separator: ", ")) }
        EarthFolderStore.prepare(EarthFolderStore.folder())
        _start = State(initialValue: Result { try AppSession.live() }.mapError { StartProblem($0) })
    }

    private var session: AppSession? {
        if case .success(let session) = start { return session }
        return nil
    }

    var body: some Scene {
        WindowGroup {
            switch start {
            case .success(let session):
                WindowContent(session: session)
                    .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                    .onAppear { quit.flush = { await session.flushOnQuit() } }
            case .failure(let problem):
                StartScreen(problem: problem)
            }
        }
        .handlesExternalEvents(matching: [])
        .windowResizability(.contentMinSize)
        .defaultWindowPlacement { _, context in
            let visible = context.defaultDisplay.visibleRect
            let share = CGFloat(Tokens.Ratio.windowOpen)
            let size = CGSize(width: visible.width * share, height: visible.height * share)
            return WindowPlacement(CGPoint(x: visible.minX + (visible.width - size.width) / 2, y: visible.minY + (visible.height - size.height) / 2),
                                   size: size)
        }
        .commands {
            ShellCommands(session: session)
            MailCommands(session: session)
            DrawsCommands(session: session)
        }
    }
}

struct StartProblem: Error {
    let resources: Bool
    let code: String
    let reading: String

    init(_ error: any Error) {
        let cause = (error as? ResourcesMissing)?.underlying ?? error
        let bridged = cause as NSError
        resources = error is ResourcesMissing
        code = bridged.domain + " " + String(bridged.code)
        reading = String(describing: cause)
    }
}

private struct StartScreen: View {
    @Environment(\.appearance) private var appearance
    let problem: StartProblem

    var body: some View {
        ContentPlaceholder(kind: .failed,
                           title: problem.resources ? appearance.text("error.resources") : Text(verbatim: appearance.format("shell.start.failed", problem.code)),
                           text: Text(verbatim: problem.reading),
                           glyph: { Glyph(.alert) },
                           action: { TextButton(label: appearance.text("shell.start.quit")) { NSApplication.shared.terminate(nil) } })
    }
}

struct WindowContent: View {
    let session: AppSession

    static var screen: PlaneSize {
        let frame = NSScreen.main?.frame ?? .zero
        return PlaneSize(width: Double(frame.width), height: Double(frame.height))
    }

    private var minimum: PlaneSize { session.desk.measure.windowMin(screen: Self.screen) }

    var body: some View {
        Frame(session: session)
            .preferredColorScheme(session.settings.appearance.scheme)
            .frame(minWidth: CGFloat(minimum.width), minHeight: CGFloat(minimum.height))
            .background(WindowConfigurator(adopt: session.shield.adopt))
            .task { await session.start() }
            .onChange(of: session.inbox.totalUnread, initial: true) { _, total in session.attention.badge(total) }
    }
}

struct WindowConfigurator: NSViewRepresentable {
    let adopt: @MainActor (NSWindow) -> Void

    func makeNSView(context: Context) -> WindowAnchor {
        let view = WindowAnchor()
        view.adopt = adopt
        return view
    }

    func updateNSView(_ view: WindowAnchor, context: Context) {
        view.adopt = adopt
    }
}

final class WindowAnchor: NSView {
    var adopt: @MainActor (NSWindow) -> Void = { _ in }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        adopt(window)
        DispatchQueue.main.async { [weak self] in
            guard let window = self?.window else { return }
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = false
            window.styleMask.remove(.fullSizeContentView)
            window.isMovableByWindowBackground = false
        }
    }
}

@MainActor
final class QuitDelegate: NSObject, NSApplicationDelegate {
    var flush: (@MainActor () async -> Void)?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        AttachmentPreview.shared.discard()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        application.activate(ignoringOtherApps: true)
        guard let window = application.windows.first(where: { $0.styleMask.contains(.titled) && $0.canBecomeMain }) else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let flush else { return .terminateNow }
        Task {
            await flush()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        AttachmentPreview.shared.discard()
    }
}
