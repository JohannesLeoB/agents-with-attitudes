import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct Fact: Identifiable {
    let id: String
    let label: Text
    let value: String
    let origin: ValueOrigin?
}
