import Core
import Foundation
import Hub

public enum DriveConfigStore {
    public static let fileName = "google-drive.json"

    private static let inert = DriveConfig(
        projectsRoot: "", forbiddenFolderIDs: [],
        offers: OfferConvention(
            incomingFolderKeyword: "", outgoingFolderKeyword: "", purchaseOrderFolderKeyword: "", invoiceFolderKeyword: "",
            offerFolderKeyword: "", orderFolderKeyword: "", prefixes: [:], documentNumberPattern: "",
            customerNumberPattern: "", versionPattern: ""))

    public static func load(in directory: URL) -> DriveConfig {
        let file = directory.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: file.path) else { return inert }
        do {
            return try JSONDecoder().decode(DriveConfig.self, from: Data(contentsOf: file))
        } catch {
            Log.failure("DriveConfigUnreadable", detail: String(describing: error))
            return inert
        }
    }
}
