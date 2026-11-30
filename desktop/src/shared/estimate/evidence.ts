// The estimate from price evidence: what the request asks for is split into parts, each part is priced from the anchors that fit it (offers read in, rules of the pack),
// the parts are summed with a correlated spread, and the confirmed calibration factors lie over the result.
import { amount, fixed, note, type Note } from './notes'
import type { Pack } from './pack'
import { decimal } from './parse'
import type { Anchor, BottomUp, Component, ComponentClass, Density, Evidence, Factor, Input, Line, Range, Requirement } from './types'
import { makeComponent, targetMatches } from './types'

// ---------------------------------------------------------------------------------------------------------------------------------- anchors

const isReleased = (anchor: Anchor) => anchor.proposedStatus.startsWith('release_')
const isSuperseded = (anchor: Anchor) => anchor.proposedStatus.startsWith('superseded_') || !!anchor.supersededBy

/** The metres an anchor's own words name ("3,5 m", "4 Meter", "2 lfm"); millimetres and areas are not lengths. */
export function lengthOf(anchor: Pick<Anchor, 'title' | 'evidenceQuote'>): number | undefined {
  const found = /([0-9]+(?:[,.][0-9]+)?)\s*(?:lfm|meter|m)(?![\p{L}\p{N}_])/iu.exec([anchor.title, anchor.evidenceQuote].join(' '))
  return found ? decimal(found[1]) : undefined
}

/** The rules of the pack as anchors: the base the estimate stands on while no offer has been read in. */
export function seedAnchors(pack: Pack): Anchor[] {
  const seed = pack.seed
  return seed.anchors.map((anchor) => ({
    candidateID: anchor.id, sourceFile: 'RULE_BASED_SEED', page: 0, project: seed.project, component: anchor.component, trade: seed.trade, priceNetGuess: anchor.price,
    confidence: seed.confidence, proposedStatus: 'release_rule_based', decisionScore: seed.confidence, title: anchor.title, evidenceQuote: anchor.quote, carryforwardRuleStatus: 'not_applicable',
    ruleSafePriceNet: anchor.price, ruleNotes: seed.notes, componentClass: anchor.componentClass as ComponentClass, sourceKind: 'rule_based_anchor' as const, equipmentDensity: 'unknown' as Density,
  }))
}

export function classify(texts: string[], pack: Pack): ComponentClass {
  const lower = texts.join(' ').toLowerCase()
  return (pack.pricing.anchorClasses.find((entry) => entry.words.some((word) => lower.includes(word)))?.componentClass as ComponentClass | undefined) ?? 'unknown_review'
}

/** One row of the company's anchor table as an anchor; a row without id or price, or one that a later row replaced, is none. Column names come from the pack. */
export function anchorFromRow(row: Record<string, string>, pack: Pack, columns: Record<string, string>): Anchor | undefined {
  const get = (name: string) => (row[columns[name] ?? ''] ?? '').trim()
  const id = get('id')
  const price = decimal(get('price')) ?? 0
  if (!id || !(price > 0) || get('supersededBy')) return undefined
  const materials = get('materials'), dimension = get('dimension'), original = get('text'), classRaw = get('componentClass')
  const component = [materials, dimension].filter(Boolean).join(' ')
  const label = [classRaw, materials, dimension].filter(Boolean).join(' ')
  const status = get('status') || 'release_candidate'
  const title = label || id
  const quote = original || label
  const known: ComponentClass[] = ['base_unit', 'kitchen_run', 'island', 'tall_cabinet_block', 'aggregate_kitchen', 'worktop_surface', 'logistics', 'appliance_handling', 'alternative', 'unknown_review']
  const confidence = Number(get('confidence').replace(',', '.')) || 0
  return {
    candidateID: id, sourceFile: get('document'), page: Math.trunc(Number(get('page'))) || 0, project: get('project'), component, trade: get('docType'), priceNetGuess: price, confidence,
    proposedStatus: status, decisionScore: confidence, title, evidenceQuote: quote, carryforwardRuleStatus: '', ruleNotes: get('scope'),
    componentClass: known.includes(classRaw as ComponentClass) ? (classRaw as ComponentClass) : classify([component, get('docType'), title, quote, status], pack), sourceKind: 'pdf_offer', equipmentDensity: 'unknown',
  }
}

/** The year in a date text (1900 to 2100). */
export function yearIn(raw?: string): number | undefined {
  if (!raw) return undefined
  for (let start = 0; start + 4 <= raw.length; start++) {
    const window = raw.slice(start, start + 4)
    if (!/^\d{4}$/.test(window)) continue
    const value = Number(window)
    if (value >= 1900 && value <= 2100) return value
  }
  return undefined
}
const inflation = { annualRate: 0.04, maxYears: 6 }
/** What a price of an earlier year is worth in the reference year: 4 % a year, at most six years. */
export const inflationFactor = (offerYear: number | undefined, referenceYear: number) =>
  offerYear === undefined || offerYear >= referenceYear ? 1 : Math.pow(1 + inflation.annualRate, Math.min(referenceYear - offerYear, inflation.maxYears))
/** The older the offer, the less it is trusted; an offer without a year counts 0.7. */
export const inflationConfidence = (offerYear: number | undefined, referenceYear: number) =>
  offerYear === undefined ? 0.7 : Math.max(0.55, 1 - Math.max(0, Math.min(referenceYear - offerYear, inflation.maxYears)) * 0.06)

/** Lines that are sums or carry-overs are no prices of a part. */
export const isSumContext = (text: string, words: string[]) => words.some((word) => text.toLowerCase().includes(word))

// ---------------------------------------------------------------------------------------------------------------------------------- density

const level = (density: Density) => ({ none: 0, low: 1, medium: 2, high: 3, very_high: 4, unknown: undefined })[density]
export function densityOfQuery(drawerCount: number, lengthM: number | undefined, bands: number[]): Density {
  if (!(drawerCount > 0) || lengthM === undefined || !(lengthM > 0) || !bands.length) return 'unknown'
  const value = drawerCount / lengthM
  if (value === 0) return 'none'
  const steps: Density[] = ['low', 'medium', 'high']
  const at = bands.slice(0, steps.length).findIndex((end) => value <= end)
  return at >= 0 ? steps[at] : 'very_high'
}
const hardIncompatible = (a: Density, b: Density) => { const x = level(a), y = level(b); return x !== undefined && y !== undefined && Math.abs(x - y) >= 2 }

// ---------------------------------------------------------------------------------------------------------------------------------- stochastic

/** SplitMix64 on BigInt: the same draws as the Swift app, so the same numbers. */
class Random {
  private state: bigint
  private static mask = (1n << 64n) - 1n
  constructor(seed: bigint) { this.state = seed }
  private next(): bigint {
    const mask = Random.mask
    this.state = (this.state + 0x9e3779b97f4a7c15n) & mask
    let z = this.state
    z = ((z ^ (z >> 30n)) * 0xbf58476d1ce4e5b9n) & mask
    z = ((z ^ (z >> 27n)) * 0x94d049bb133111ebn) & mask
    return z ^ (z >> 31n)
  }
  private unit() { return (Number(this.next() >> 11n) + 0.5) / 2 ** 53 }
  normal() { const u1 = this.unit(), u2 = this.unit(); return Math.sqrt(-2 * Math.log(u1)) * Math.cos(2 * Math.PI * u2) }
}

export type Summary = { low: number; median: number; mean: number; high: number; relativeWidth: number }
const summary = (low: number, median: number, mean: number, high: number): Summary => ({ low, median, mean, high, relativeWidth: median > 0 ? (high - low) / (2 * median) : 1 })
const percentile = (sorted: number[], p: number) => {
  if (!sorted.length) return 0
  if (sorted.length === 1) return sorted[0]
  const rank = p * (sorted.length - 1)
  const lower = Math.floor(rank)
  const upper = Math.min(lower + 1, sorted.length - 1)
  const fraction = rank - lower
  return sorted[lower] * (1 - fraction) + sorted[upper] * fraction
}
export const sigmaOf = (relativeSpread: number) => {
  const clamped = Math.min(0.95, Math.max(0, relativeSpread))
  return clamped > 0 ? Math.log((1 + clamped) / (1 - clamped)) / (2 * 1.2816) : 0
}
/** The sum of lognormal parts with a common influence: 20 000 draws from a fixed seed, so the same request gives the same band. */
export function aggregate(parts: { median: number; sigma: number }[], correlation = 0.35, draws = 20_000, seed = 0x5eed1234abcd0001n): Summary {
  const active = parts.filter((part) => part.median > 0).map((part) => ({ median: part.median, sigma: Math.max(0, part.sigma) }))
  if (!active.length) return summary(0, 0, 0, 0)
  const medianSum = active.reduce((sum, part) => sum + part.median, 0)
  const deterministic = active.filter((part) => part.sigma === 0).reduce((sum, part) => sum + part.median, 0)
  const spread = active.filter((part) => part.sigma > 0)
  if (!spread.length) return summary(medianSum, medianSum, medianSum, medianSum)
  const rho = Math.min(1, Math.max(0, correlation))
  const [common, own] = [Math.sqrt(rho), Math.sqrt(1 - rho)]
  const random = new Random(seed)
  const totals: number[] = []
  let sumForMean = 0
  for (let i = 0; i < draws; i++) {
    const shared = random.normal()
    let sum = deterministic
    for (const part of spread) sum += part.median * Math.exp(part.sigma * (common * shared + own * random.normal()))
    totals.push(sum)
    sumForMean += sum
  }
  totals.sort((a, b) => a - b)
  return summary(percentile(totals, 0.1), percentile(totals, 0.5), sumForMean / draws, percentile(totals, 0.9))
}
export const confidenceOf = (evidenceScore: number, relativeWidth: number) =>
  Math.max(0.1, Math.min(0.95, Math.sqrt(Math.max(0, evidenceScore) * Math.max(0.1, Math.min(1, 1 - relativeWidth)))))

// ---------------------------------------------------------------------------------------------------------------------------------- bottom up

const cabinetsIn = (pack: Pack, widthM: number) => (pack.cost.cabinetWidthM > 0 ? widthM / pack.cost.cabinetWidthM : 0)
const laborPerCabinet = (pack: Pack) => pack.cost.stages.reduce((sum, stage) => sum + stage.ratePerHour * (stage.minutesPerCabinet / 60), 0)
function frontPrice(pack: Pack, materials: string[]) {
  const chosen = pack.cost.frontMaterials.find((front) => front.materials.length > 0 && front.materials.some((m) => materials.includes(m))) ?? pack.cost.frontMaterials.find((front) => front.materials.length === 0)
  return { price: chosen?.perM2 ?? 0, label: chosen?.label ?? '' }
}
/** What the parts cost to make: labour of the shop's stages and material of the cabinets and fronts. The floor an estimate should not fall below. */
export function bottomUp(pack: Pack, components: Component[]): BottomUp {
  const model = pack.cost
  let cabinets = 0, frontArea = 0
  const materials = [...new Set(components.flatMap((c) => c.materials))]
  for (const c of components) {
    switch (c.componentClass) {
      case 'kitchen_run': cabinets += cabinetsIn(pack, c.quantity); frontArea += c.quantity * model.baseFrontHeightM; break
      case 'base_unit': { const width = c.widthM ?? (c.unit === 'piece' ? model.cabinetWidthM : c.quantity); cabinets += Math.max(1, cabinetsIn(pack, width)); frontArea += width * model.baseFrontHeightM; break }
      case 'tall_cabinet_block': { const width = c.widthM ?? c.quantity; cabinets += Math.max(1, cabinetsIn(pack, width)); frontArea += width * (c.heightM ?? model.tallHeightM); break }
      case 'island': { const width = c.widthM ?? (c.unit === 'm2' ? Math.max(model.islandMinWidthM, Math.sqrt(c.quantity)) : c.quantity); cabinets += cabinetsIn(pack, width) * model.islandFactor; frontArea += width * model.islandFrontHeightM * model.islandFrontSides; break }
      default: break
    }
  }
  if (!(cabinets > 0)) return { laborNet: 0, materialNet: 0, total: 0, cabinetEquivalents: 0, frontAreaM2: 0, assumptions: [] }
  const labor = model.stages.reduce((sum, stage) => sum + stage.ratePerHour * (stage.minutesPerCabinet / 60) * cabinets, 0)
  const front = frontPrice(pack, materials)
  const material = cabinets * model.cabinetSurfaceM2 * model.boardPerM2 + frontArea * front.price
  return {
    laborNet: labor, materialNet: material, total: labor + material, cabinetEquivalents: cabinets, frontAreaM2: frontArea,
    assumptions: [
      note('estimate.bottomUp.cabinetEquivalent', String(model.cabinetWidthM)), note('estimate.bottomUp.labor', amount(laborPerCabinet(pack))),
      note('estimate.bottomUp.cabinetMaterial', String(model.cabinetSurfaceM2), amount(model.boardPerM2)), note('estimate.bottomUp.front', front.label, amount(front.price), fixed(frontArea, 1)), note('estimate.bottomUp.floor'),
    ],
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- resolve

/** The parts the request needs priced: the components, a drawer part for the drawers named, a logistics part when delivery or several kinds of part are in play. */
export function resolve(pack: Pack, request: Input): Requirement[] {
  const parts: Component[] = []
  for (const original of request.components) {
    const part = { ...original }
    if (part.type === 'base_cabinet_run' && part.quantity <= 1 && part.unit === 'lfm') { part.unit = 'piece'; part.componentClass = 'base_unit' }
    parts.push(part)
    if (original.drawerCount > 0) {
      parts.push(makeComponent({ type: 'drawer_addon', quantity: original.drawerCount, unit: 'piece', drawerCount: original.drawerCount, materials: original.materials.filter((m) => pack.pricing.addonMaterials.includes(m)), scopeNotes: [note('estimate.note.drawerFromText')], componentClass: 'base_unit' }))
    }
  }
  const needsLogistics = request.scope.includesDelivery || request.scope.includesInstallation || parts.filter((c) => c.componentClass !== 'base_unit').length >= 2
  if (needsLogistics && !parts.some((c) => c.componentClass === 'logistics')) parts.push(makeComponent({ type: 'delivery', quantity: 1, unit: 'scope', scopeNotes: [note('estimate.note.logisticsSeparate')], componentClass: 'logistics' }))
  return parts.map((component) => requirementOf(component, request))
}
function requirementOf(component: Component, request: Input): Requirement {
  const make = (allowed: ComponentClass[], forbidden: ComponentClass[], minEvidenceCount: number, maxScaleFactor: number): Requirement => ({ component, allowed, forbidden, minEvidenceCount, maxScaleFactor })
  if (component.componentClass === 'base_unit' || component.type === 'drawer_addon' || component.unit === 'piece') return make(['base_unit'], ['aggregate_kitchen', 'island', 'tall_cabinet_block', 'worktop_surface', 'logistics', 'alternative', 'unknown_review'], 1, 1.4)
  switch (component.componentClass) {
    case 'kitchen_run': return make(request.components.length >= 3 ? ['kitchen_run', 'aggregate_kitchen'] : ['kitchen_run'], ['base_unit', 'island', 'tall_cabinet_block', 'worktop_surface', 'alternative', 'unknown_review'], 2, 1.8)
    case 'island': return make(['island'], ['aggregate_kitchen', 'kitchen_run', 'tall_cabinet_block', 'worktop_surface', 'alternative', 'unknown_review'], 2, 1.8)
    case 'tall_cabinet_block': return make(['tall_cabinet_block'], ['aggregate_kitchen', 'kitchen_run', 'island', 'worktop_surface', 'alternative', 'unknown_review'], 1, 1.6)
    case 'worktop_surface': return make(['worktop_surface'], ['aggregate_kitchen', 'kitchen_run', 'island', 'alternative', 'unknown_review'], 2, 2)
    case 'logistics': return make(['logistics'], ['aggregate_kitchen', 'worktop_surface', 'alternative', 'unknown_review'], 1, 1.5)
    case 'aggregate_kitchen': return make(['kitchen_run', 'island', 'tall_cabinet_block', 'aggregate_kitchen'], ['alternative', 'unknown_review'], 3, 1.4)
    default: return make([component.componentClass], ['alternative', 'unknown_review'], 1, 1.5)
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- price of a part

const atom = 'component_price_atom'
const mentions = (text: string, words: string[]) => words.some((word) => text.includes(word))

function scopeCompatible(pack: Pack, anchor: Anchor, requirement: Requirement): boolean {
  const rules = pack.pricing, component = requirement.component
  if (component.type === 'drawer_addon') {
    const lower = [anchor.candidateID, anchor.component, anchor.title].join(' ').toLowerCase()
    if (mentions(lower, rules.addonRejectWords)) return false
    return anchor.sourceKind === 'rule_based_anchor' && mentions(lower, rules.addonAnchorWords)
  }
  if (component.componentClass === 'base_unit') {
    const lower = [anchor.component, anchor.title, anchor.evidenceQuote].join(' ').toLowerCase()
    if (component.unit === 'piece') {
      if (anchor.sourceKind !== 'rule_based_anchor' && anchor.ruleNotes !== atom) return false
      if (anchor.ruleNotes === atom && rules.singleUnitAtomMax !== undefined && anchor.priceNetGuess > rules.singleUnitAtomMax) return false
    }
    if (mentions(lower, rules.addonWords)) return false
    if (mentions(lower, rules.largeUnitWords)) return anchor.sourceKind === 'rule_based_anchor' && !!rules.ruleAnchorPrefix && anchor.candidateID.startsWith(rules.ruleAnchorPrefix)
  }
  if (component.componentClass === 'worktop_surface' && component.unit === 'm2' && anchor.ruleNotes !== atom) return false
  if (component.componentClass === 'logistics' && rules.logisticsMax !== undefined && anchor.priceNetGuess > rules.logisticsMax) return false
  return true
}
const queryDensity = (pack: Pack, component: Component) => densityOfQuery(component.drawerCount, component.unit === 'lfm' ? component.quantity : component.widthM, pack.pricing.densityBands)

function score(pack: Pack, anchor: Anchor, requirement: Requirement): number {
  const component = requirement.component, w = pack.pricing.weights
  let total = anchor.decisionScore + anchor.confidence
  const lower = [anchor.component, anchor.title, anchor.evidenceQuote, anchor.ruleNotes].join(' ').toLowerCase()
  if (anchor.ruleNotes === atom) total += w.atom
  if (anchor.sourceKind === 'rule_based_anchor') total += w.rule
  for (const material of component.materials) if (lower.includes(material.toLowerCase())) total += w.material
  if (component.type === 'drawer_addon') {
    if (mentions(lower, pack.pricing.addonWords)) total += w.addon
    for (const rule of pack.pricing.materials) if (component.materials.includes(rule.material) && lower.includes(rule.material)) total += rule.addonBonus ?? 0
  }
  if (component.componentClass === 'base_unit' && mentions(lower, pack.pricing.singleUnitWords)) total += w.singleUnit
  if (component.componentClass === 'kitchen_run') for (const word of pack.pricing.runWords) if (lower.includes(word.word)) total += word.bonus
  if (component.componentClass === 'kitchen_run' || component.componentClass === 'aggregate_kitchen') {
    const query = level(queryDensity(pack, component)), own = level(anchor.equipmentDensity)
    if (query !== undefined && own !== undefined) { if (query === own) total += w.densitySame; else if (Math.abs(query - own) === 1) total += w.densityNear }
  }
  for (const rule of pack.pricing.materials) if (component.materials.includes(rule.material) && lower.includes(rule.material)) total += rule.bonus
  if (mentions(lower, pack.pricing.alternativeWords)) total += w.alternative
  return total
}

/** The anchors that may price this part, best first. */
export function selectCandidates(pack: Pack, requirement: Requirement, anchors: Anchor[]): Anchor[] {
  return anchors
    .filter((anchor) => !isSuperseded(anchor) && (isReleased(anchor) || anchor.sourceKind === 'rule_based_anchor'))
    .filter((anchor) => !requirement.forbidden.includes(anchor.componentClass) && requirement.allowed.includes(anchor.componentClass))
    .filter((anchor) => {
      if (anchor.componentClass === 'alternative') return false
      const status = anchor.carryforwardRuleStatus.toLowerCase()
      const safe = status.startsWith('double_ep_gp') || status.includes('double_e_g_price')
      if (isSumContext(anchor.evidenceQuote, pack.pricing.sumWords) && !safe) return false
      const component = requirement.component
      if (component.componentClass === 'kitchen_run' || component.componentClass === 'aggregate_kitchen') {
        const query = queryDensity(pack, component)
        if (query !== 'unknown' && hardIncompatible(query, anchor.equipmentDensity)) return false
      }
      return scopeCompatible(pack, anchor, requirement)
    })
    .map((anchor) => ({ anchor, value: score(pack, anchor, requirement) }))
    .filter((entry) => entry.value > 0)
    .sort((a, b) => (a.value === b.value ? b.anchor.decisionScore - a.anchor.decisionScore : b.value - a.value))
    .map((entry) => entry.anchor)
}

function adjustedPrice(pack: Pack, anchor: Anchor, requirement: Requirement): number {
  const component = requirement.component, rules = pack.pricing
  const base = anchor.ruleSafePriceNet ?? anchor.priceNetGuess
  if (anchor.sourceKind === 'rule_based_anchor') {
    const rule = rules.ruleAnchors.find((entry) => entry.id === anchor.candidateID)
    if (!rule) return base * (component.unit === 'piece' ? component.quantity : 1)
    if (!component.materials.includes(rule.material)) return 0
    if (rule.byArea) return base * Math.max(1, (component.widthM ?? component.quantity) * (component.depthM ?? 1))
    return base * component.quantity
  }
  let price = base
  if (anchor.ruleNotes === atom) {
    const lower = [anchor.component, anchor.title, anchor.evidenceQuote].join(' ').toLowerCase()
    if (lower.includes('per_lfm')) {
      const length = component.unit === 'piece' ? component.widthM ?? pack.cost.cabinetWidthM : component.quantity
      const scaled = base * length
      return component.componentClass === 'base_unit' && component.unit === 'piece' ? Math.max(scaled, rules.singleUnitMin) : scaled
    }
    if (lower.includes('per_m2')) {
      let adjusted = base * component.quantity
      for (const area of rules.areaFactors) if (component.materials.some((m) => area.materials.includes(m))) adjusted *= area.factor
      return adjusted
    }
    return base * (component.unit === 'piece' ? component.quantity : 1)
  }
  const sourceLength = lengthOf(anchor)
  if (sourceLength !== undefined && sourceLength > 0 && component.quantity > 0 && component.unit === 'lfm') price *= Math.min(requirement.maxScaleFactor, Math.max(rules.weights.minScale, component.quantity / sourceLength))
  const named = [anchor.title, anchor.evidenceQuote].join(' ').toLowerCase()
  for (const rule of rules.materials) if (component.materials.includes(rule.material) && !named.includes(rule.material)) price *= rule.missingFactor
  return price
}

export function priceOf(pack: Pack, requirement: Requirement, candidates: Anchor[]): number {
  if (!candidates.length) return 0
  if (requirement.component.type === 'drawer_addon') {
    const additive = candidates.filter((c) => c.sourceKind === 'rule_based_anchor').reduce((sum, c) => sum + adjustedPrice(pack, c, requirement), 0)
    if (additive > 0) return additive
  }
  const w = pack.pricing.weights
  let sum = 0, weights = 0
  for (const candidate of candidates) {
    const weight = Math.max(w.minWeight, candidate.decisionScore + (candidate.sourceKind === 'rule_based_anchor' ? w.ruleWeight : 0))
    sum += adjustedPrice(pack, candidate, requirement) * weight
    weights += weight
  }
  return weights === 0 ? 0 : sum / weights
}

function spreadOf(pack: Pack, requirement: Requirement, evidenceCount: number, candidates: Anchor[]): number {
  const spread = pack.pricing.spread
  if (requirement.component.sizeQuality !== 'measured') return spread.unmeasured
  if (requirement.component.type !== 'drawer_addon') {
    const unit = candidates.map((c) => adjustedPrice(pack, c, requirement)).filter((price) => price > 0).sort((a, b) => a - b)
    if (unit.length >= 2) {
      const median = unit[Math.floor(unit.length / 2)]
      if (median > 0) {
        const half = (unit[unit.length - 1] - unit[0]) / (2 * median)
        return Math.min(spread.max, Math.max(requirement.component.componentClass === 'base_unit' ? spread.floorSingleUnit : spread.floor, half))
      }
    }
  }
  if (requirement.component.componentClass === 'base_unit') return spread.singleUnit
  if (evidenceCount >= spread.manyFrom) return spread.many
  if (evidenceCount >= spread.fewFrom) return spread.few
  return spread.one
}

const evidenceOf = (anchor: Anchor): Evidence => {
  const length = lengthOf(anchor)
  return {
    priceAnchorID: anchor.candidateID, sourceFile: anchor.sourceFile, page: anchor.page, project: anchor.project, component: anchor.component, scope: `${anchor.componentClass} · ${anchor.sourceKind}`,
    confidence: anchor.confidence, netPrice: anchor.ruleSafePriceNet ?? anchor.priceNetGuess, unitPrice: length !== undefined && length > 0 ? anchor.priceNetGuess / length : anchor.sourceKind === 'rule_based_anchor' ? anchor.priceNetGuess : undefined,
    quote: anchor.evidenceQuote, risksExcluded: [note('estimate.risk.noSums')],
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- estimate

export type Applied = { factorID: string; reason: string; target: string; multiplier: number; appliedDeltaNet: number }
export type EvidenceResult = {
  request: Input; lines: Line[]; baseTotal: Range; total: Range; baseLabor: number; labor: number; applications: Applied[]; confidence: number
  evidence: Evidence[]; dataGaps: Note[]; excludedRisks: Note[]; scopeNotes: Note[]; bottomUp: BottomUp
}

function applyFactors(pack: Pack, baseTotal: Range, lines: Line[], all: Factor[]): { total: Range; applications: Applied[] } {
  const factors = all.filter((factor) => factor.status === 'active')
  if (!factors.length || !(baseTotal.expected > 0)) return { total: baseTotal, applications: [] }
  let expected = baseTotal.expected
  const applications: Applied[] = []
  for (const factor of factors) {
    const basis = factor.target === 'whole_estimate' ? baseTotal.expected : lines.filter((line) => targetMatches(factor.target, line.component, pack.pricing.frontMaterials)).reduce((sum, line) => sum + line.priceRange.expected, 0)
    if (!(basis > 0)) continue
    const delta = basis * (factor.multiplier - 1)
    expected += delta
    applications.push({ factorID: factor.id, reason: factor.reason, target: factor.target, multiplier: factor.multiplier, appliedDeltaNet: delta })
  }
  if (!(expected > 0)) return { total: baseTotal, applications }
  const ratio = expected / baseTotal.expected
  return { total: { low: baseTotal.low * ratio, expected, high: baseTotal.high * ratio }, applications }
}

export function estimateFromEvidence(pack: Pack, request: Input, anchors: Anchor[], factors: Factor[]): EvidenceResult {
  const requirements = resolve(pack, request)
  const lines: Line[] = []
  const allEvidence: Evidence[] = []
  const dataGaps: Note[] = []
  let missing = 0
  for (const requirement of requirements) {
    const candidates = selectCandidates(pack, requirement, anchors)
    if (candidates.length < requirement.minEvidenceCount) dataGaps.push(note('estimate.gap.evidenceShort', String(candidates.length), String(requirement.minEvidenceCount), `estimate.componentType.${requirement.component.type}`))
    if (!candidates.length) { missing++; continue }
    const chosen = candidates.slice(0, 5)
    const evidence = chosen.map(evidenceOf)
    const expected = priceOf(pack, requirement, chosen)
    const spread = spreadOf(pack, requirement, chosen.length, chosen)
    lines.push({
      component: requirement.component, priceRange: { low: expected * (1 - spread), expected, high: expected * (1 + spread) }, evidence,
      rationale: note('estimate.rationale', [...requirement.allowed].sort().join(', '), [...requirement.forbidden].sort().join(', '), String(evidence.length)),
    })
    allEvidence.push(...evidence)
  }
  const parts = lines.map((line) => {
    const { expected, high } = line.priceRange
    return { median: expected, sigma: sigmaOf(expected > 0 ? Math.max(0, (high - expected) / expected) : 0) }
  })
  const summary = aggregate(parts)
  const expected = Math.round(summary.mean)
  const baseTotal: Range = { low: Math.round(summary.low), expected, high: Math.round(summary.high) }
  for (const requirement of requirements) if (requirement.component.scopeNotes.some((n) => n.key === 'estimate.note.sizeUnusual')) dataGaps.push(note('estimate.gap.sizeUnusual', `estimate.componentType.${requirement.component.type}`))

  const evidenceConfidence = allEvidence.length ? allEvidence.reduce((sum, e) => sum + e.confidence, 0) / allEvidence.length : 0.2
  const evidenceScore = Math.max(0.1, Math.min(0.95, evidenceConfidence - dataGaps.length * 0.04))
  let confidence = confidenceOf(evidenceScore, summary.relativeWidth)
  if (missing > 0) {
    confidence = Math.max(0.1, confidence * Math.pow(0.6, missing))
    dataGaps.push(note('estimate.gap.missingComponents', String(missing)))
  }
  const labor = pack.cost.laborShare
  const calibration = applyFactors(pack, baseTotal, lines, factors)
  const floor = bottomUp(pack, requirements.map((r) => r.component))
  if (floor.total > 0 && calibration.total.expected / floor.total < 0.95) dataGaps.push(note('estimate.gap.belowFloor', String(Math.round(floor.total))))
  return {
    request, lines, baseTotal, total: calibration.total, baseLabor: expected * labor, labor: calibration.total.expected * labor, applications: calibration.applications, confidence,
    evidence: allEvidence.slice(0, 12), dataGaps,
    excludedRisks: ['atomic', 'carryover', 'netTotal', 'vat', 'alternative'].map((name) => note(`estimate.excluded.${name}`)),
    scopeNotes: request.scope.notes.length ? request.scope.notes : [note('estimate.scope.default')], bottomUp: floor,
  }
}
