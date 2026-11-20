import Airtable
import Assistant
import Chrome
import ClickUp
import Clockodo
import Core
import Design
import Draws
import Estimate
import Foundation
import Google
import Hub
import Mail
import Microsoft
import Observation
import Project
import Sevdesk
import Shipping
import Stash
import Storage

@MainActor
@Observable
final class ToolUse {
    private(set) var counts: [ToolUser: Int] = [:]

    func count(_ groups: [ToolGroup]) {
        var next: [ToolUser: Int] = [:]
        for group in groups {
            guard let user = group.user else { continue }
            next[user, default: 0] += group.tools.count
        }
        if next != counts { counts = next }
    }

    func count(_ user: ToolUser) -> Int { counts[user] ?? 0 }
}
