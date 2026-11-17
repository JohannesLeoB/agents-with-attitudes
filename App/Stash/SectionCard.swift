import Chrome
import Design
import Stash
import SwiftUI

struct SectionCard<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let title: String
    var symbol: String = ""
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(text: Text(verbatim: title))
            VStack(alignment: .leading, spacing: Raster.listInset) {
                content
            }
            .padding(Raster.rowInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        }
    }
}
