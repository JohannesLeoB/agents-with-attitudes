import Foundation

struct CabinetEngine: Sendable {
    let params: CabinetParameters
    let pack: EstimatePack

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
        let (lo, hi) = spec.frontExecution.thin
            ? (params.bandLowThin, params.bandHighThin) : (params.bandLow, params.bandHigh)
        let range = PriceRange(low: expected * Decimal(finite: lo), expected: expected, high: expected * Decimal(finite: hi), currency: "EUR")

        let hourlyRate = spec.installationHourlyRate.map { Decimal(finite: $0) } ?? params.installationHourlyRate
        let installationShare = Decimal(finite: Double(spec.cabinetCount)) * Decimal(finite: params.installationHoursPerCabinet) * hourlyRate + travel
        let withoutInstallation = max(Decimal(0), expected - installationShare)

        var assumptions: [EstimateNote] = [
            EstimateNote("estimate.cabinet.calibration"),
            EstimateNote("estimate.cabinet.fixedBase", [EstimateNote.amount(fix)]),
            EstimateNote("estimate.cabinet.variable", [EstimateNote.amount(params.variablePerCabinet), String(spec.cabinetCount), EstimateNote.fixed(multiplier, digits: 2), spec.frontExecution.label]),
            EstimateNote("estimate.cabinet.allIn", [spec.installationBasis.localizationKey]),
        ]
        if spec.drawersLegrabox + spec.drawersSolid > 0 {
            assumptions.append(EstimateNote("estimate.cabinet.drawers", [String(spec.drawersLegrabox), EstimateNote.amount(params.drawerLegraboxPrice), String(spec.drawersSolid), EstimateNote.amount(params.drawerSolidPrice)]))
        }
        if travel > 0 {
            assumptions.append(EstimateNote("estimate.cabinet.travel", [EstimateNote.amount(travel), String(Int(spec.distanceKm ?? 0)), String(Int(params.travelFreeKm)), EstimateNote.amount(params.travelPerKm)]))
        }
        if spec.frontExecution.thin {
            assumptions.append(EstimateNote("estimate.cabinet.thinPrior", [spec.frontExecution.label]))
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
            CabinetCalibrationTarget.frontFactor(spec.frontExecution.id).key: multiplier,
            "montage_stunden_pro_korpus": params.installationHoursPerCabinet,
            "montage_stundensatz_default": hourlyRate.double,
        ]
        if spec.drawersLegrabox > 0 { snapshot["schub_legrabox_eur"] = params.drawerLegraboxPrice.double }
        if spec.drawersSolid > 0 { snapshot["schub_holz_eur"] = params.drawerSolidPrice.double }
        if travel > 0 { snapshot["anfahrt_pro_km"] = params.travelPerKm.double }
        if let workshop = params.workshopKey(for: spec.workshop) {
            snapshot[CabinetCalibrationTarget.workshopFactor(workshop).key] = workshopFactor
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
        let cost = CostModel(pack.cost)
        for component in components {
            switch component.componentClass {
            case .kitchenRun: cabinets += cost.cabinets(in: component.widthM ?? component.quantity)
            case .baseUnit: cabinets += max(1.0, component.widthM.map(cost.cabinets(in:)) ?? 1)
            case .tallCabinetBlock: cabinets += max(1.0, cost.cabinets(in: component.widthM ?? component.quantity))
            case .island: cabinets += cost.cabinets(in: component.widthM ?? component.quantity) * cost.islandFactor
            case .aggregateKitchen:
                if let measured = component.widthM { cabinets += cost.cabinets(in: measured) }
                else if component.unit == .runningMetre { cabinets += cost.cabinets(in: component.quantity) }
            default: break
            }
            drawers += component.drawerCount
        }
        let execution = FrontExecution.infer(from: materials, in: pack)
        let solidDrawers = execution.solidDrawers
            || materials.contains(where: { pack.solidDrawerMaterials.contains($0.lowercased()) }) ? drawers : 0
        let legraboxDrawers = drawers - solidDrawers
        let installationNote = EstimateNote("estimate.scope.installationIncluded")
        let basis: InstallationBasis = scope.includesInstallation ? .included : (scope.notes.contains(installationNote) ? .separate : .unknown)
        return CabinetSpec(cabinetCount: Int(cabinets.rounded()), frontExecution: execution,
                           drawersLegrabox: legraboxDrawers, drawersSolid: solidDrawers,
                           distanceKm: distanceKm, installationBasis: basis)
    }
}
