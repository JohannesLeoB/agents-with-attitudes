import Foundation

struct CabinetSpec: Equatable, Sendable {
    var cabinetCount: Int
    var frontExecution: FrontExecution
    var drawersLegrabox: Int
    var drawersSolid: Int
    var distanceKm: Double?
    var installationBasis: InstallationBasis
    var installationHourlyRate: Double?
    var workshop: String?

    init(cabinetCount: Int, frontExecution: FrontExecution, drawersLegrabox: Int = 0,
         drawersSolid: Int = 0, distanceKm: Double? = nil, installationBasis: InstallationBasis = .included,
         installationHourlyRate: Double? = nil, workshop: String? = nil) {
        self.cabinetCount = max(0, cabinetCount)
        self.frontExecution = frontExecution
        self.drawersLegrabox = max(0, drawersLegrabox)
        self.drawersSolid = max(0, drawersSolid)
        self.distanceKm = distanceKm
        self.installationBasis = installationBasis
        self.installationHourlyRate = installationHourlyRate
        self.workshop = workshop
    }
}

enum InstallationBasis: String, Sendable {
    case included
    case separate
    case unknown

    var localizationKey: String { "estimate.installation.\(rawValue)" }
}
