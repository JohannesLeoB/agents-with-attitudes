import Foundation

public struct EstimateOverride: Sendable, Equatable {
    var cabinetCount: Int?
    var frontExecution: String?
    var drawersLegrabox: Int?
    var drawersSolid: Int?
    var workshop: String?
    var distanceKm: Double?

    public init(cabinetCount: Int? = nil, frontExecution: String? = nil,
                drawersLegrabox: Int? = nil, drawersSolid: Int? = nil,
                workshop: String? = nil, distanceKm: Double? = nil) {
        self.cabinetCount = cabinetCount
        self.frontExecution = frontExecution
        self.drawersLegrabox = drawersLegrabox
        self.drawersSolid = drawersSolid
        self.workshop = workshop
        self.distanceKm = distanceKm
    }

    var isEmpty: Bool {
        cabinetCount == nil && frontExecution == nil && drawersLegrabox == nil
            && drawersSolid == nil && workshop == nil && distanceKm == nil
    }

    var openFields: [String] {
        var out: [String] = []
        if cabinetCount == nil { out.append("estimate.field.cabinetCount") }
        if frontExecution == nil { out.append("estimate.field.frontExecution") }
        if workshop == nil { out.append("estimate.field.workshop") }
        return out
    }
}
