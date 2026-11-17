import Chrome
import Design
import Stash
import SwiftUI

struct VoltageBadge: View {
    let volts: Double?
    var body: some View {
        if let volts {
            Badge(text: "\(NumberText.format(volts)) V", style: .inverse, symbol: "bolt.fill")
        }
    }
}
