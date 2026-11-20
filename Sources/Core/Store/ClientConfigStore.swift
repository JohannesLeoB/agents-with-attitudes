import Foundation

public struct ClientConfigStore: Sendable {
    private let file: URL

    public init(file: URL) {
        self.file = file
    }

    public func load() throws -> ClientConfig {
        struct Raw: Decodable {
            let clientID: String?
            let clientSecret: String?
        }
        guard let data = try? Data(contentsOf: file) else { throw SignInFailure.clientConfigMissing(file.path) }
        guard let raw = try? JSONDecoder().decode(Raw.self, from: data) else {
            throw SignInFailure.clientConfigInvalid(file.path)
        }
        let id = raw.clientID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let secret = raw.clientSecret?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !id.isEmpty else { throw SignInFailure.clientConfigInvalid(file.path) }
        return ClientConfig(clientID: id, clientSecret: secret)
    }
}
