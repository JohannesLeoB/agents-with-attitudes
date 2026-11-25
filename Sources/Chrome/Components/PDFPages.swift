import AppKit
import Design
import PDFKit
import SwiftUI

public struct PDFPages: NSViewRepresentable {
    @Environment(\.appearance) private var appearance
    let url: URL

    public init(url: URL) {
        self.url = url
    }

    public func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = true
        view.pageShadowsEnabled = true
        return view
    }

    public func updateNSView(_ view: PDFView, context: Context) {
        view.backgroundColor = NSColor(appearance.color(\.well))
        guard view.document?.documentURL != url else { return }
        view.document = PDFDocument(url: url)
        view.autoScales = true
    }
}
