import Foundation

public protocol DatasetSourcePort: Sendable {
    var kind: String { get }
    var inlet: String { get }
    var titleKey: String { get }
    func spaces() async throws -> [SourceChoice]
    func sheets(in space: String) async throws -> [SourceSheet]
    func pull(_ link: DatasetLink, since: Date?, progress: @escaping @Sendable (Int) -> Void) async throws -> SourcePull
    func fetch(_ files: [SourceFile], into folder: URL) async throws -> SourceFetch
}
