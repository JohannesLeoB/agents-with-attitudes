import AppKit
import QuickLookUI
import SwiftUI

public struct MediaPreview: NSViewRepresentable {
    let url: URL
    let stamp: String

    public init(url: URL, stamp: String) {
        self.url = url
        self.stamp = stamp
    }

    public final class Coordinator {
        var shown: String?
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeNSView(context: Context) -> NSView {
        let holder = NSView()
        if let preview = QLPreviewView(frame: .zero, style: .normal) {
            preview.autoresizingMask = [.width, .height]
            preview.shouldCloseWithWindow = false
            holder.addSubview(preview)
        }
        return holder
    }

    public func updateNSView(_ view: NSView, context: Context) {
        guard context.coordinator.shown != stamp, let preview = view.subviews.first as? QLPreviewView else { return }
        preview.frame = view.bounds
        preview.previewItem = url as NSURL
        preview.refreshPreviewItem()
        context.coordinator.shown = stamp
    }

    public static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        (view.subviews.first as? QLPreviewView)?.close()
    }
}
