import Design
import SwiftUI

public struct BlockHead: View {
    @Environment(\.appearance) private var appearance
    private let key: String?
    private let text: Text?
    private let detail: Text?
    private let truncation: Text.TruncationMode
    private let help: Text?

    public init(key: String, detail: Text? = nil, help: Text? = nil) {
        self.key = key
        text = nil
        self.detail = detail
        truncation = .tail
        self.help = help
    }

    public init(text: Text, detail: Text? = nil, truncation: Text.TruncationMode = .tail, help: Text? = nil) {
        key = nil
        self.text = text
        self.detail = detail
        self.truncation = truncation
        self.help = help
    }

    public var body: some View {
        Group {
            if let help {
                SectionHead(text: text ?? appearance.text(key ?? ""), detail: detail, truncation: truncation) { HelpMark(help) }
            } else {
                SectionHead(text: text ?? appearance.text(key ?? ""), detail: detail, truncation: truncation)
            }
        }
        .padding(.horizontal, Raster.listInset)
    }
}
