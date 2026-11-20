import Core
import Design
import Foundation

public enum SupplyEngine {
    public static func socket(for wanted: Set<Capability>, among sockets: [Socket]) -> Socket? {
        let fitting = sockets.filter { wanted.isSubset(of: $0.capabilities) }
        guard var socket = fitting.min(by: { $0.capabilities.count < $1.capabilities.count }) else { return nil }
        socket.capabilities = wanted
        return socket
    }

    public static func widened(_ renewal: Renewal, to capabilities: Set<Capability>, among sockets: [Socket]) -> Renewal? {
        let fitting = sockets.filter { $0.provider == renewal.socket.provider && capabilities.isSubset(of: $0.capabilities) }
        guard var socket = fitting.min(by: { $0.capabilities.count < $1.capabilities.count }) else { return nil }
        socket.capabilities = capabilities
        return Renewal(socket: socket, values: renewal.values)
    }
}
