import Design
import SwiftUI

public struct BlockHead: View {
    @Environment(\.appearance) private var appearance
    private let key: String?
    private let text: Text?
    private let detail: Text?
    private let truncation: Text.TruncationMode

    public init(key: String, detail: Text? = nil) {
        self.key = key
        text = nil
        self.detail = detail
        truncation = .tail
    }

    public init(text: Text, detail: Text? = nil, truncation: Text.TruncationMode = .tail) {
        key = nil
        self.text = text
        self.detail = detail
        self.truncation = truncation
    }

    public var body: some View {
        SectionHead(text: text ?? appearance.text(key ?? ""), detail: detail, truncation: truncation)
            .padding(.horizontal, Raster.listInset)
    }
}
