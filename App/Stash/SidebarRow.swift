import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct SidebarRow: View {
    let icon: Icon
    let title: String
    let count: Int
    let selected: Bool
    let attention: Bool
    var level = 0
    let action: () -> Void

    var body: some View {
        LaneRow(path: icon.path, label: Text(verbatim: title), selected: selected,
                count: count > 0 ? Format.number(count) : nil,
                countTone: selected ? \.onInverseSecondary : attention ? \.signal : \.inkTertiary, level: level, action: action)
    }
}
