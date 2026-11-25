import AppKit
import Airtable
import Hub

/// Hidden mode: `--airtable-export <connector> <base> <folder> [table …]` writes an Airtable base as it comes into a folder, read with the connector's stored key.
@MainActor
enum AirtableCopy {
    static let flag = "--airtable-export"

    static func runIfAsked() {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.count > index + 3 else { return }
        let connector = arguments[index + 1], base = arguments[index + 2]
        let folder = URL(fileURLWithPath: arguments[index + 3], isDirectory: true)
        let tables = Array(arguments.dropFirst(index + 4))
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
