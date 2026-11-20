import Core

extension ZipArchive.Failure {
    var key: String {
        switch self {
        case .notAnArchive: "stash.zip.notAnArchive"
        case .unsupported: "stash.zip.unsupported"
        case .tooLarge: "stash.zip.tooLarge"
        case .corrupt: "stash.zip.corrupt"
        }
    }
}
