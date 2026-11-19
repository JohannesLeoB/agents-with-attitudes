import Core
import Foundation
import Storage
import os

enum ToolAccessEngine {
    static func allowed(_ tools: [any ToolPort], privacy: PrivacySnapshot, kits: Set<ToolKit>? = nil) -> [any ToolPort] {
        tools.filter { privacy.shares($0.privacy) && (kits?.contains($0.kit) ?? true) }
    }
}
