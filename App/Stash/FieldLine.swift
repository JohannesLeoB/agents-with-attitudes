import SwiftUI

struct FieldLine: Identifiable {
    let id: String
    let label: Text
    let value: String
    var origin: [String]?
    var changed = false
}
