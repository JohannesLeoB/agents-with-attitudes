import Design
import SwiftUI

public struct BlockHead: View {
    @Environment(\.appearance) private var appearance
    private let key: String?
    private let text: Text?
    private let truncation: Text.TruncationMode

    public init(key: String) {
        self.key = key
        text = nil
        truncation = .tail
    }

    public init(text: Text, truncation: Text.TruncationMode = .tail) {
        key = nil
        self.text = text
        self.truncation = truncation
    }

    public var body: some View {
        SectionHead(text: text ?? appearance.text(key ?? ""), truncation: truncation)
            .padding(.horizontal, Raster.listInset)
    }
}
