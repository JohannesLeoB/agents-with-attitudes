import CryptoKit
import Foundation

public struct PkceChallenge: Sendable {
    public static let method = "S256"
    private static let verifierBytes = 64

    public let verifier: String
    public let challenge: String

    public static func generate(unavailable: any Error) throws -> PkceChallenge {
        var bytes = [UInt8](repeating: 0, count: verifierBytes)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { throw unavailable }
        let verifier = URLSafeEngine.encodeURL(Data(bytes))
        let challenge = URLSafeEngine.encodeURL(Data(SHA256.hash(data: Data(verifier.utf8))))
        return PkceChallenge(verifier: verifier, challenge: challenge)
    }
}
