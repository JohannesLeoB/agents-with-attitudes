import Chrome
import Design
import SwiftUI

struct PrintPreview: View {
    @Environment(\.appearance) private var appearance
    let url: URL
    let close: () -> Void
    let output: () -> Void

    var body: some View {
        DialogSheet(title: appearance.text("draws.preview"), lead: Text(verbatim: url.lastPathComponent), close: .done,
                    action: appearance.text("draws.compile"), size: .page, tall: true, onClose: close, onAction: {
                        close()
                        output()
                    }) {
            PDFPages(url: url)
                .clipShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
                .padding(.horizontal, Raster.listInset)
        }
    }
}
