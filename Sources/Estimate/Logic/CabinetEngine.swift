import Foundation

struct CabinetEngine: Sendable {
    let params: CabinetParameters

    func estimate(_ spec: CabinetSpec) -> CabinetEstimate {
        let fix = params.fixedBase

        var travel = Decimal(0)
        if let km = spec.distanceKm, km > params.travelFreeKm {
            travel = Decimal(finite: km - params.travelFreeKm) * params.travelPerKm
        }

        let multiplier = params.frontMultiplier(for: spec.frontExecution)
        let variable = params.variablePerCabinet * Decimal(finite: Double(spec.cabinetCount)) * Decimal(finite: multiplier)

        let drawers = params.drawerLegraboxPrice * Decimal(finite: Double(spec.drawersLegrabox))
            + params.drawerSolidPrice * Decimal(finite: Double(spec.drawersSolid))

        let workshopFactor = params.workshopFactor(for: spec.workshop)
        let expected = (fix + variable + drawers) * Decimal(finite: workshopFactor) + travel
        let (lo, hi) = spec.frontExecution.isThinPrior
            ? (params.bandLowThin, params.bandHighThin) : (params.bandLow, params.bandHigh)
        let range = PriceRange(low: expected * Decimal(finite: lo), expected: expected, high: expected * Decimal(finite: hi), currency: "EUR")

        let hourlyRate = spec.installationHourlyRate.map { Decimal(finite: $0) } ?? params.installationHourlyRate
        let installationShare = Decimal(finite: Double(spec.cabinetCount)) * Decimal(finite: params.installationHoursPerCabinet) * hourlyRate + travel
        let withoutInstallation = max(Decimal(0), expected - installationShare)

        var assumptions: [EstimateNote] = [
            EstimateNote("estimate.cabinet.calibration"),
            EstimateNote("estimate.cabinet.fixedBase", [EstimateNote.amount(fix)]),
            EstimateNote("estimate.cabinet.variable", [EstimateNote.amount(params.variablePerCabinet), String(spec.cabinetCount), EstimateNote.fixed(multiplier, digits: 2), spec.frontExecution.localizationKey]),
            EstimateNote("estimate.cabinet.allIn", [spec.installationBasis.localizationKey]),
        ]
        if spec.drawersLegrabox + spec.drawersSolid > 0 {
            assumptions.append(EstimateNote("estimate.cabinet.drawers", [String(spec.drawersLegrabox), EstimateNote.amount(params.drawerLegraboxPrice), String(spec.drawersSolid), EstimateNote.amount(params.drawerSolidPrice)]))
        }
        if travel > 0 {
            assumptions.append(EstimateNote("estimate.cabinet.travel", [EstimateNote.amount(travel), String(Int(spec.distanceKm ?? 0)), String(Int(params.travelFreeKm)), EstimateNote.amount(params.travelPerKm)]))
        }
        if spec.frontExecution.isThinPrior {
            assumptions.append(EstimateNote("estimate.cabinet.thinPrior", [spec.frontExecution.localizationKey]))
        }
        if workshopFactor != 1.0 {
            assumptions.append(EstimateNote("estimate.cabinet.workshopFactor", [EstimateNote.fixed(workshopFactor, digits: 2), spec.workshop ?? "?"]))
        } else if spec.workshop == nil {
            assumptions.append(EstimateNote("estimate.cabinet.workshopUnknown"))
        }
        assumptions.append(EstimateNote("estimate.cabinet.installationShare", [EstimateNote.amount(installationShare), String(spec.cabinetCount), EstimateNote.fixed(params.installationHoursPerCabinet, digits: 1), EstimateNote.amount(hourlyRate), EstimateNote.amount(withoutInstallation)]))

        var snapshot: [String: Double] = [
            "fixkosten_sockel": fix.double,
            "variabel_pro_korpus": params.variablePerCabinet.double,
            "front_faktor_\(spec.frontExecution.rawValue)": multiplier,
            "montage_stunden_pro_korpus": params.installationHoursPerCabinet,
            "montage_stundensatz_default": hourlyRate.double,
        ]
        if spec.drawersLegrabox > 0 { snapshot["schub_legrabox_eur"] = params.drawerLegraboxPrice.double }
        if spec.drawersSolid > 0 { snapshot["schub_holz_eur"] = params.drawerSolidPrice.double }
        if travel > 0 { snapshot["anfahrt_pro_km"] = params.travelPerKm.double }
        if let workshop = spec.workshop, workshop.isEmpty == false {
            let key = CabinetCalibrationTarget.workshopFactor(normalizedWorkshop(workshop)).key
            snapshot[key] = workshopFactor
        }

        return CabinetEstimate(
            range: range, fixedCost: fix, travel: travel, variable: variable, drawers: drawers,
            installationShare: installationShare, furnitureWithoutInstallation: withoutInstallation,
            cabinetCount: spec.cabinetCount, frontExecution: spec.frontExecution,
            assumptions: assumptions, excludes: Exclusion.allCases, parameterSnapshot: snapshot)
    }

    func spec(components: [EstimateComponent], scope: ScopeFlags, distanceKm: Double?) -> CabinetSpec {
        var cabinets = 0.0
        var drawers = 0
        let materials = components.reduce(into: Set<String>()) { $0.formUnion($1.materials) }
        for component in components {
            let width = CostModel.cabinetWidthM
            switch component.componentClass {
            case .kitchenRun: cabinets += (component.widthM ?? component.quantity) / width
            case .baseUnit: cabinets += max(1.0, (component.widthM ?? width) / width)
            case .tallCabinetBlock: cabinets += max(1.0, (component.widthM ?? component.quantity) / width)
            case .island: cabinets += ((component.widthM ?? component.quantity) / width) * CostModel.islandFactor
            case .aggregateKitchen:
                if let measured = component.widthM { cabinets += measured / width }
                else if component.unit == .runningMetre { cabinets += component.quantity / width }
            default: break
            }
            drawers += component.drawerCount
        }
        let execution = FrontExecution.infer(from: materials)
        let solidDrawers = execution == .veneer
            || materials.contains(where: { ["massiv", "eiche", "nussbaum"].contains($0.lowercased()) }) ? drawers : 0
        let legraboxDrawers = drawers - solidDrawers
        let installationNote = EstimateNote("estimate.scope.installationIncluded")
        let basis: InstallationBasis = scope.includesInstallation ? .included : (scope.notes.contains(installationNote) ? .separate : .unknown)
        return CabinetSpec(cabinetCount: Int(cabinets.rounded()), frontExecution: execution,
                           drawersLegrabox: legraboxDrawers, drawersSolid: solidDrawers,
                           distanceKm: distanceKm, installationBasis: basis)
    }

    private func normalizedWorkshop(_ name: String) -> String {
        let tokens = name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        for token in tokens where params.workshopFactors[token] != nil { return token }
        return tokens.first ?? name.lowercased()
    }
}
