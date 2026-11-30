// The kitchen model: a fixed base plus a price per cabinet, times the front's factor, plus drawers, times the workshop's factor, plus travel.
// Its numbers come in layers (the pack's, the company's, the ones the user's corrections promoted) and each value remembers which layer it came from.
import { amount, fixed, note, type Note } from './notes'
import type { Front, Pack } from './pack'
import type { Component, Range, Scope } from './types'

/** Where a base value came from: the pack, the company's own table, a promoted correction, or what the user typed for this estimate. */
export type Source = 'pack' | 'company' | 'learned' | 'input'
export const frontPrefix = 'front_faktor_'
export const workshopPrefix = 'werkstatt_faktor_'

export type Parameters = {
  fixedBase: number; variablePerCabinet: number; frontMultipliers: Record<string, number>; drawerLegraboxPrice: number; drawerSolidPrice: number
  travelPerKm: number; travelFreeKm: number; installationHoursPerCabinet: number; installationHourlyRate: number
  bandLow: number; bandHigh: number; bandLowThin: number; bandHighThin: number; workshopFactors: Record<string, number>
  /** For every key set so far: the layer that set it. */
  sources: Record<string, Source>
}

const zero: Parameters = {
  fixedBase: 0, variablePerCabinet: 0, frontMultipliers: {}, drawerLegraboxPrice: 0, drawerSolidPrice: 0, travelPerKm: 0, travelFreeKm: 0, installationHoursPerCabinet: 0, installationHourlyRate: 0,
  bandLow: 1, bandHigh: 1, bandLowThin: 1, bandHighThin: 1, workshopFactors: {}, sources: {},
}

/** The parameters with the values of `values` laid over `fallback`; every key in `values` is marked as coming from `source`. */
export function layer(values: Record<string, number>, fallback: Parameters, source: Source): Parameters {
  const pick = (key: string, was: number) => (values[key] ?? was)
  const fronts = { ...fallback.frontMultipliers }
  const workshops = { ...fallback.workshopFactors }
  const sources = { ...fallback.sources }
  for (const [key, value] of Object.entries(values)) {
    if (!Number.isFinite(value)) continue
    sources[key] = source
    if (key.startsWith(frontPrefix)) fronts[key.slice(frontPrefix.length)] = value
    if (key.startsWith(workshopPrefix)) workshops[key.slice(workshopPrefix.length)] = value
  }
  return {
    fixedBase: pick('fixkosten_sockel', fallback.fixedBase), variablePerCabinet: pick('variabel_pro_korpus', fallback.variablePerCabinet), frontMultipliers: fronts,
    drawerLegraboxPrice: pick('schub_legrabox_eur', fallback.drawerLegraboxPrice), drawerSolidPrice: pick('schub_holz_eur', fallback.drawerSolidPrice),
    travelPerKm: pick('anfahrt_pro_km', fallback.travelPerKm), travelFreeKm: pick('anfahrt_frei_km', fallback.travelFreeKm),
    installationHoursPerCabinet: pick('montage_stunden_pro_korpus', fallback.installationHoursPerCabinet), installationHourlyRate: pick('montage_stundensatz_default', fallback.installationHourlyRate),
    bandLow: pick('band_low', fallback.bandLow), bandHigh: pick('band_high', fallback.bandHigh), bandLowThin: pick('band_low_thin', fallback.bandLowThin), bandHighThin: pick('band_high_thin', fallback.bandHighThin),
    workshopFactors: workshops, sources,
  }
}

/** The pack's own numbers: the base the layers lie on. */
export function seed(pack: Pack): Parameters {
  const base = layer(pack.cabinet, zero, 'pack')
  const fronts = Object.fromEntries(pack.fronts.map((front) => [front.id, front.multiplier]))
  const sources = { ...base.sources, ...Object.fromEntries(pack.fronts.map((front) => [frontPrefix + front.id, 'pack' as Source])) }
  return { ...base, frontMultipliers: fronts, sources }
}

export const frontMultiplier = (params: Parameters, front: FrontExecution) => params.frontMultipliers[front.id] ?? front.multiplier

/** The key a workshop's name stands for: the whole name squeezed, or the first word that has a factor, else the squeezed name. */
export function workshopKey(params: Parameters, name?: string): string | undefined {
  if (!name) return undefined
  const joined = [...name.toLowerCase()].filter((c) => /[\p{L}\p{N}]/u.test(c)).join('')
  if (params.workshopFactors[joined] !== undefined) return joined
  for (const token of name.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean)) if (params.workshopFactors[token] !== undefined) return token
  return joined || undefined
}
export const workshopFactor = (params: Parameters, name?: string) => {
  const key = workshopKey(params, name)
  return key === undefined ? 1 : params.workshopFactors[key] ?? 1
}

// ---------------------------------------------------------------------------------------------------------------------------------- fronts

export type FrontExecution = Pick<Front, 'id' | 'label' | 'multiplier' | 'thin' | 'solidDrawers'>
export const frontNamed = (id: string, pack: Pack): FrontExecution | undefined => pack.fronts.find((front) => front.id === id.toLowerCase())
/** The first front (in the pack's order) whose signal words one of the materials contains; else the front without signals. */
export function frontInfer(materials: string[], pack: Pack): FrontExecution {
  const lowered = materials.map((material) => material.toLowerCase())
  const hit = pack.fronts.find((front) => front.signals.some((signal) => lowered.some((material) => material.includes(signal))))
  return hit ?? pack.fronts.find((front) => front.signals.length === 0) ?? { id: '', label: '', multiplier: 1, thin: false, solidDrawers: false }
}

// ---------------------------------------------------------------------------------------------------------------------------------- engine

export type InstallationBasis = 'included' | 'separate' | 'unknown'
export type Spec = {
  cabinetCount: number; frontExecution: FrontExecution; drawersLegrabox: number; drawersSolid: number; distanceKm?: number
  installationBasis: InstallationBasis; installationHourlyRate?: number; workshop?: string
}
export type Basis = { key: string; value: number; source: Source }
export type Exclusion = 'worktop' | 'appliances' | 'margin'
export const exclusions: Exclusion[] = ['worktop', 'appliances', 'margin']
export type CabinetEstimate = {
  range: Range; fixedCost: number; travel: number; variable: number; drawers: number; installationShare: number; furnitureWithoutInstallation: number
  cabinetCount: number; frontExecution: FrontExecution; assumptions: Note[]; excludes: Exclusion[]; parameterSnapshot: Record<string, number>
  /** The base values this estimate stood on, each with where it came from. */
  basis: Basis[]
}

export const cabinetsIn = (pack: Pack, widthM: number) => (pack.cost.cabinetWidthM > 0 ? widthM / pack.cost.cabinetWidthM : 0)

export function cabinetEstimate(params: Parameters, spec: Spec): CabinetEstimate {
  const fix = params.fixedBase
  const travel = spec.distanceKm !== undefined && spec.distanceKm > params.travelFreeKm ? (spec.distanceKm - params.travelFreeKm) * params.travelPerKm : 0
  const multiplier = frontMultiplier(params, spec.frontExecution)
  const variable = params.variablePerCabinet * spec.cabinetCount * multiplier
  const drawers = params.drawerLegraboxPrice * spec.drawersLegrabox + params.drawerSolidPrice * spec.drawersSolid
  const factor = workshopFactor(params, spec.workshop)
  const expected = (fix + variable + drawers) * factor + travel
  const [lo, hi] = spec.frontExecution.thin ? [params.bandLowThin, params.bandHighThin] : [params.bandLow, params.bandHigh]
  const range: Range = { low: expected * lo, expected, high: expected * hi }
  const hourlyRate = spec.installationHourlyRate ?? params.installationHourlyRate
  const installationShare = spec.cabinetCount * params.installationHoursPerCabinet * hourlyRate + travel
  const withoutInstallation = Math.max(0, expected - installationShare)

  const assumptions: Note[] = [
    note('estimate.cabinet.calibration'),
    note('estimate.cabinet.fixedBase', amount(fix)),
    note('estimate.cabinet.variable', amount(params.variablePerCabinet), String(spec.cabinetCount), fixed(multiplier, 2), spec.frontExecution.label),
    note('estimate.cabinet.allIn', `estimate.installation.${spec.installationBasis}`),
  ]
  if (spec.drawersLegrabox + spec.drawersSolid > 0) assumptions.push(note('estimate.cabinet.drawers', String(spec.drawersLegrabox), amount(params.drawerLegraboxPrice), String(spec.drawersSolid), amount(params.drawerSolidPrice)))
  if (travel > 0) assumptions.push(note('estimate.cabinet.travel', amount(travel), String(Math.trunc(spec.distanceKm ?? 0)), String(Math.trunc(params.travelFreeKm)), amount(params.travelPerKm)))
  if (spec.frontExecution.thin) assumptions.push(note('estimate.cabinet.thinPrior', spec.frontExecution.label))
  if (factor !== 1) assumptions.push(note('estimate.cabinet.workshopFactor', fixed(factor, 2), spec.workshop ?? '?'))
  else if (spec.workshop === undefined) assumptions.push(note('estimate.cabinet.workshopUnknown'))
  assumptions.push(note('estimate.cabinet.installationShare', amount(installationShare), String(spec.cabinetCount), fixed(params.installationHoursPerCabinet, 1), amount(hourlyRate), amount(withoutInstallation)))

  const frontKey = frontPrefix + spec.frontExecution.id
  const snapshot: Record<string, number> = {
    fixkosten_sockel: fix, variabel_pro_korpus: params.variablePerCabinet, [frontKey]: multiplier,
    montage_stunden_pro_korpus: params.installationHoursPerCabinet, montage_stundensatz_default: hourlyRate,
  }
  if (spec.drawersLegrabox > 0) snapshot['schub_legrabox_eur'] = params.drawerLegraboxPrice
  if (spec.drawersSolid > 0) snapshot['schub_holz_eur'] = params.drawerSolidPrice
  if (travel > 0) snapshot['anfahrt_pro_km'] = params.travelPerKm
  const workshop = workshopKey(params, spec.workshop)
  if (workshop !== undefined) snapshot[workshopPrefix + workshop] = factor

  const sourceOf = (key: string): Source => (key === 'montage_stundensatz_default' && spec.installationHourlyRate !== undefined ? 'input' : params.sources[key] ?? 'pack')
  const keys = [...Object.keys(snapshot), ...(travel > 0 ? ['anfahrt_frei_km'] : []), ...(spec.frontExecution.thin ? ['band_low_thin', 'band_high_thin'] : ['band_low', 'band_high'])]
  const values: Record<string, number> = { ...snapshot, anfahrt_frei_km: params.travelFreeKm, [spec.frontExecution.thin ? 'band_low_thin' : 'band_low']: lo, [spec.frontExecution.thin ? 'band_high_thin' : 'band_high']: hi }
  const basis = keys.filter((key) => !key.startsWith(workshopPrefix) || params.workshopFactors[key.slice(workshopPrefix.length)] !== undefined).map((key) => ({ key, value: values[key], source: sourceOf(key) }))

  return { range, fixedCost: fix, travel, variable, drawers, installationShare, furnitureWithoutInstallation: withoutInstallation, cabinetCount: spec.cabinetCount, frontExecution: spec.frontExecution, assumptions, excludes: exclusions, parameterSnapshot: snapshot, basis }
}

/** Cabinets, front and drawers of what the request named; the count and the front are what a Draws variant hands over directly. */
export function specOf(pack: Pack, components: Component[], scope: Scope, distanceKm?: number): Spec {
  let cabinets = 0
  let drawers = 0
  const materials = [...new Set(components.flatMap((c) => c.materials))]
  for (const c of components) {
    switch (c.componentClass) {
      case 'kitchen_run': cabinets += cabinetsIn(pack, c.widthM ?? c.quantity); break
      case 'base_unit': cabinets += Math.max(1, c.widthM === undefined ? 1 : cabinetsIn(pack, c.widthM)); break
      case 'tall_cabinet_block': cabinets += Math.max(1, cabinetsIn(pack, c.widthM ?? c.quantity)); break
      case 'island': cabinets += cabinetsIn(pack, c.widthM ?? c.quantity) * pack.cost.islandFactor; break
      case 'aggregate_kitchen':
        if (c.widthM !== undefined) cabinets += cabinetsIn(pack, c.widthM)
        else if (c.unit === 'lfm') cabinets += cabinetsIn(pack, c.quantity)
        break
      default: break
    }
    drawers += c.drawerCount
  }
  const execution = frontInfer(materials, pack)
  const solid = execution.solidDrawers || materials.some((m) => pack.solidDrawerMaterials.includes(m.toLowerCase())) ? drawers : 0
  const installed = note('estimate.scope.installationIncluded')
  const basis: InstallationBasis = scope.includesInstallation ? 'included' : scope.notes.some((n) => n.key === installed.key) ? 'separate' : 'unknown'
  return { cabinetCount: Math.round(cabinets), frontExecution: execution, drawersLegrabox: drawers - solid, drawersSolid: solid, distanceKm, installationBasis: basis }
}
