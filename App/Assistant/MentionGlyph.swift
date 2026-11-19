import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

enum MentionGlyph {
    static func of(_ kind: Mention.Kind) -> Icon {
        switch kind {
        case .project: .folder
        case .customer: .building
        case .contact: .person
        case .item: .tag
        case .mail: .envelope
        case .file: .doc
        case .dataset: .grid
        case .note: .docText
        }
    }
}
