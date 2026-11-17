import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct FactGroup: Identifiable {
    let key: String
    let facts: [Fact]

    var id: String { key }
}
