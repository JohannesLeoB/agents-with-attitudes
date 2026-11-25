import AppKit
import Airtable
import Hub

@MainActor
enum AirtableCopy {
    static let flag = "--airtable-export"

    static func runIfAsked() {
        var given = CommandLine.arguments.drop { $0 != flag }.dropFirst()
        guard let connector = given.popFirst(), let base = given.popFirst(), let path = given.popFirst() else { return }
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        let tables = Array(given)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let run = PartsSheet.Run()
        Task { @MainActor in
            do {
                let client = TableClient(credentials: Airtable.CredentialsStore(keychain: KeychainStore(), connector: connector), http: URLSession.shared)
                let counts = try await client.copy(space: base, tables: tables, into: folder)
                for (table, count) in counts.sorted(by: { $0.key < $1.key }) { print(table + ": " + String(count)) }
                run.code = 0
            } catch {
                FileHandle.standardError.write(Data((String(describing: error) + "\n").utf8))
                run.code = 1
            }
        }
        while run.code == nil { _ = RunLoop.main.run(mode: .default, before: Date.now.addingTimeInterval(1)) }
        exit(run.code ?? 1)
    }
}
