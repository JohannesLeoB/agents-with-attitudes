import Chrome
import Design
import SwiftUI

/// The print output as it will leave the app: every page, zoomable and scrollable, with the output itself one click away.
struct PrintPreview: View {
    @Environment(\.appearance) private var appearance
    let url: URL
    let close: () -> Void
    let output: () -> Void

    var body: some View {
        DialogSheet(title: appearance.text("draws.preview"), lead: Text(verbatim: url.lastPathComponent), close: .done,
                    action: appearance.text("draws.compile"), tall: true, onClose: close, onAction: {
                        close()
                        output()
                    }) {
            MediaPreview(url: url, stamp: url.path)
                .frame(minWidth: CGFloat(Tokens.Size.previewSheetWidth), minHeight: CGFloat(Tokens.Size.previewSheetHeight))
                .padding(.horizontal, Raster.listInset)
        }
    }
}
