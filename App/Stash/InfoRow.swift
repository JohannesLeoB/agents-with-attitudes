import Chrome
import Design
import Stash
import SwiftUI

struct InfoRow: View {
    @Environment(\.appearance) private var appearance
    let label: String
    let value: String
    var origin: ValueOrigin? = nil

    var body: some View {
        if !value.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: Raster.gap) {
                Text(label).font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))
                    .frame(width: CGFloat(Tokens.Size.fieldLabelMinWidth), alignment: .leading)
                Text(value).font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.ink)).textSelection(.enabled)
                Spacer(minLength: 0)
                if let origin {
                    CertaintyDot(level: origin.locallyChanged ? .likely : .sure, label: Text(verbatim: origin.text))
                }
            }
        }
    }
}
