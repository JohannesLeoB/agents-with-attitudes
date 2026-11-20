import Core
import Foundation

public struct Connections {
    public let access: any AccessPort
    public let setup: any SetupPort
    public let rules: any RulesPort

    public init(access: any AccessPort, setup: any SetupPort, rules: any RulesPort) {
        self.access = access
        self.setup = setup
        self.rules = rules
    }
}
