// The estimator: a request in words (or a count of cabinets from a Draws variant) becomes an estimate card. A kitchen is priced by the kitchen model, anything else by price evidence.
// The numbers come in layers: the pack's, the company's own table, the values a promoted correction set. The card names the layer of every base value, and when the company's values
// could not be loaded it says so; it never passes the pack's numbers off as the company's.
import { cabinetEstimate, frontInfer, frontNamed, layer, seed, specOf, type Basis, type Parameters, type Source } from './cabinet'
import { estimateFromEvidence, seedAnchors } from './evidence'
import { type Ledger, type Summary } from './learning'
import { note, type Note } from './notes'
import type { Pack } from './pack'
import { requestParser } from './parse'
import type { Anchor, Component, Factor, Reason, Target } from './types'

/** What the user fixes for one estimate; whatever is left out the estimator takes from the text or assumes, and says so. */
export type Override = { cabinetCount?: number; frontExecution?: string; drawersLegrabox?: number; drawersSolid?: number; workshop?: string; distanceKm?: number }

export type Loaded<T> = { state: 'notSet' } | { state: 'loaded'; value: T } | { state: 'failed'; failure: Note }
export type Deps = {
  pack: Pack
  ledger: Ledger
  /** The company's own values of the kitchen model (its table of key and value). */
  company: () => Promise<Loaded<Record<string, number>>>
  /** The company's table of prices read from offers, as anchors. */
  corpus: () => Promise<Loaded<Anchor[]>>
  referenceYear: () => number
}

export type BasisSource = Source | 'offer'
/** One base value an estimate stood on, with the layer it came from. A value of an offer names the file and page in `detail`. */
export type BasisValue = { key: string; label?: string; value: number; unit: 'eur' | 'factor' | 'hours' | 'km'; source: BasisSource; detail?: string }
export type CardLine = { label: Note; amount?: number; kind: 'estimated' | 'open' }
export type SetupState = { company: Loaded<unknown>['state']; companyFailure?: Note; corpus: Loaded<unknown>['state']; corpusFailure?: Note }
export type Card = {
  estimateID: string
  projectID: string
  /** Which way it was priced: by the kitchen model or by price evidence. */
  model: 'cabinet' | 'evidence'
  minNet: number; midNet: number; maxNet: number
  /** The middle before the confirmed calibration factors lay over it. */
  baseMidNet: number
  confidence: number
  evidenceCount: number
  costFloor: number
  costFloorRatio: number
  hints: Note[]
  lines: CardLine[]
  excludes: Note[]
  basis: BasisValue[]
  setup: SetupState
  /** The words or the plan the estimate came from. */
  request: string
  origin?: string
  madeAt: string
}

const cabinetConfidence = 0.65
const assumedCabinetCount = 7
const previewID = 'preview'
const noProject = ''

const unitOf = (key: string): BasisValue['unit'] =>
  key.includes('faktor') || key.startsWith('band_') ? 'factor' : key.startsWith('montage_stunden') ? 'hours' : key === 'anfahrt_frei_km' ? 'km' : 'eur'

export class Estimator {
  private parameters: Loaded<Record<string, number>> | undefined
  constructor(private readonly deps: Deps) {}

  /** Reads the company's values again at the next estimate. */
  refresh() { this.parameters = undefined }

  private async company(): Promise<Loaded<Record<string, number>>> {
    if (this.parameters) return this.parameters
    const loaded = await this.deps.company()
    if (loaded.state === 'loaded') this.parameters = loaded
    return loaded
  }

  /** The parameters of the kitchen model with the company's and the learned values laid over the pack's. */
  async parametersNow(): Promise<{ params: Parameters; company: Loaded<Record<string, number>> }> {
    const company = await this.company()
    let params = seed(this.deps.pack)
    if (company.state === 'loaded') params = layer(company.value, params, 'company')
    params = layer(this.deps.ledger.learnedValues(), params, 'learned')
    return { params, company }
  }

  async estimate(request: { text: string; projectID?: string; override?: Override; keep?: boolean; origin?: string }): Promise<Card> {
    const { pack, ledger } = this.deps
    const parser = requestParser(pack)
    const input = parser.parse(request.text)
    const override = request.override ?? {}
    const keep = request.keep ?? true
    const projectID = request.projectID ?? noProject
    const kitchen = parser.isKitchen(request.text) || override.cabinetCount !== undefined || this.isKitchenInput(input.components)
    const made = new Date().toISOString().replace(/\.\d+Z$/, 'Z')

    if (kitchen) {
      const { params, company } = await this.parametersNow()
      const spec = specOf(pack, input.components, input.scope, override.distanceKm)
      let sizeHint: Note | undefined
      if (override.cabinetCount !== undefined && override.cabinetCount > 0) spec.cabinetCount = override.cabinetCount
      if (override.frontExecution !== undefined) spec.frontExecution = frontNamed(override.frontExecution, pack) ?? frontInfer([override.frontExecution], pack)
      if (override.drawersLegrabox !== undefined && override.drawersLegrabox >= 0) spec.drawersLegrabox = override.drawersLegrabox
      if (override.drawersSolid !== undefined && override.drawersSolid >= 0) spec.drawersSolid = override.drawersSolid
      if (override.workshop !== undefined) spec.workshop = override.workshop
      if (spec.cabinetCount < 1) { spec.cabinetCount = assumedCabinetCount; sizeHint = note('estimate.hint.sizeMissing') }
      const cabinet = cabinetEstimate(params, spec)
      const open = [override.cabinetCount === undefined && 'estimate.field.cabinetCount', override.frontExecution === undefined && 'estimate.field.frontExecution', override.workshop === undefined && 'estimate.field.workshop'].filter(Boolean) as string[]
      const hints: Note[] = [...(sizeHint ? [sizeHint] : []), ...input.components.flatMap((c) => c.scopeNotes), ...cabinet.assumptions, ...cabinet.excludes.map((name) => note('estimate.hint.excluded', `estimate.exclude.${name}`))]
      if (open.length) hints.push(note('estimate.hint.openFields', ...open))
      const setup = this.setupOf(company, undefined)
      if (company.state === 'failed') hints.unshift(note('estimate.hint.companyFailed'))
      const card: Card = {
        estimateID: previewID, projectID, model: 'cabinet', minNet: cabinet.range.low, midNet: cabinet.range.expected, maxNet: cabinet.range.high, baseMidNet: cabinet.range.expected, confidence: cabinetConfidence,
        evidenceCount: 0, costFloor: 0, costFloorRatio: 0, hints,
        lines: [
          { label: note('estimate.line.furniture'), amount: cabinet.furnitureWithoutInstallation, kind: 'estimated' as const },
          { label: note('estimate.line.installation'), amount: cabinet.installationShare, kind: 'estimated' as const },
          ...cabinet.excludes.map((name) => ({ label: note(`estimate.exclude.${name}.label`), kind: 'open' as const })),
        ],
        excludes: cabinet.excludes.map((name) => note(`estimate.exclude.${name}`)),
        basis: cabinet.basis.map(basisOf), setup, request: request.text, origin: request.origin, madeAt: made,
      }
      if (!keep) return card
      const session = ledger.saveSession({ requestText: input.rawText, baseLow: cabinet.range.low, baseMid: cabinet.range.expected, baseHigh: cabinet.range.high, laborValue: cabinet.installationShare, evidenceIDs: [], lines: [] })
      ledger.saveCabinetSnapshot(session.id, cabinet.parameterSnapshot)
      const kept = { ...card, estimateID: session.id }
      ledger.saveCard(session.id, projectID, kept)
      return kept
    }

    const { anchors, setup } = await this.anchors()
    const factors = ledger.activeFactors()
    const result = estimateFromEvidence(pack, input, anchors.list, factors)
    const floor = result.bottomUp.total
    const origins = new Map(anchors.list.map((a) => [a.candidateID, anchors.source(a)]))
    const basis: BasisValue[] = result.lines.flatMap((line) => line.evidence.map((e): BasisValue => ({
      key: e.priceAnchorID, label: e.component || e.priceAnchorID, value: e.netPrice, unit: 'eur', source: origins.get(e.priceAnchorID) ?? 'pack', detail: [e.sourceFile, e.page ? `S. ${e.page}` : '', e.project].filter(Boolean).join(' · '),
    })))
    const hints: Note[] = [...result.scopeNotes, ...result.dataGaps, ...input.components.flatMap((c) => c.scopeNotes), ...result.applications.map((a) => note('estimate.hint.factorApplied', `estimate.target.${a.target}`, String(Math.round((a.multiplier - 1) * 100))))]
    if (setup.corpus === 'failed') hints.unshift(note('estimate.hint.corpusFailed'))
    const card: Card = {
      estimateID: previewID, projectID, model: 'evidence', minNet: result.total.low, midNet: result.total.expected, maxNet: result.total.high, baseMidNet: result.baseTotal.expected, confidence: result.confidence,
      evidenceCount: result.evidence.length, costFloor: floor, costFloorRatio: result.total.expected > 0 ? floor / result.total.expected : 0, hints,
      lines: result.lines.map((line) => ({ label: note(`estimate.componentType.${line.component.type}`), amount: line.priceRange.expected, kind: 'estimated' as const })),
      excludes: result.excludedRisks, basis, setup, request: request.text, origin: request.origin, madeAt: made,
    }
    if (!keep) return card
    const session = ledger.saveSession({
      requestText: input.rawText, baseLow: result.baseTotal.low, baseMid: result.baseTotal.expected, baseHigh: result.baseTotal.high, laborValue: result.baseLabor, evidenceIDs: result.evidence.map((e) => e.priceAnchorID),
      lines: result.lines.map((line) => ({ componentClass: line.component.componentClass, componentType: line.component.type, target: targetOf(line.component), low: line.priceRange.low, mid: line.priceRange.expected, high: line.priceRange.high, evidenceIDs: line.evidence.map((e) => e.priceAnchorID) })),
    })
    const kept = { ...card, estimateID: session.id }
    ledger.saveCard(session.id, projectID, kept)
    return kept
  }

  private isKitchenInput(components: Component[]): boolean {
    if (components.some((c) => ['kitchen_run', 'island', 'aggregate_kitchen'].includes(c.componentClass))) return true
    return components.filter((c) => c.componentClass === 'base_unit' || c.componentClass === 'tall_cabinet_block').length >= 2
  }

  private setupOf(company: Loaded<unknown>, corpus: Loaded<unknown> | undefined): SetupState {
    return {
      company: company.state, companyFailure: company.state === 'failed' ? company.failure : undefined,
      corpus: corpus?.state ?? 'notSet', corpusFailure: corpus?.state === 'failed' ? corpus.failure : undefined,
    }
  }

  /** The anchors of the evidence path: the company's table (else the pack's rules), the confirmed offers and the confirmed positions. */
  private async anchors(): Promise<{ anchors: { list: Anchor[]; source: (a: Anchor) => BasisSource }; setup: SetupState }> {
    const { pack, ledger } = this.deps
    const [corpus, company] = [await this.deps.corpus(), await this.company()]
    const rules = seedAnchors(pack)
    const rows = corpus.state === 'loaded' ? corpus.value : []
    const known = new Set(rows.map((a) => a.candidateID))
    const base = rows.length ? [...rows, ...rules.filter((a) => !known.has(a.candidateID))] : rules
    const learned = ledger.learnedAnchors(this.deps.referenceYear())
    const positions = ledger.positionAnchors()
    const fromCompany = new Set(rows.map((a) => a.candidateID))
    const learnedIDs = new Set([...learned, ...positions].map((a) => a.candidateID))
    return {
      anchors: { list: [...base, ...learned, ...positions], source: (a) => (learnedIDs.has(a.candidateID) ? 'learned' : fromCompany.has(a.candidateID) ? 'company' : 'pack') },
      setup: this.setupOf(company, corpus),
    }
  }

  // ------------------------------------------------------------------------------------------------------------------------------ learning

  /** The user changes an estimate as a whole by a factor (1.1 is ten percent more). `learn` lets the correction count towards a candidate. */
  adjust(request: { estimateID: string; factor: number; reason?: Reason; ground: string; learn: boolean }) {
    const card = this.deps.ledger.cardOfSession(request.estimateID) as Pick<Card, 'midNet' | 'baseMidNet'> | undefined
    const percent = (request.factor - 1) * 100
    return this.deps.ledger.appendAdjustment({
      sessionID: request.estimateID, percentDelta: percent, euroDelta: card ? card.midNet * request.factor - card.baseMidNet : undefined,
      reason: request.reason ?? 'gut_feeling', target: 'whole_estimate', learn: request.learn, note: request.ground,
    })
  }
  /** The user says what a value of the kitchen model really was (an offer, an invoice). */
  correct(request: { estimateID: string; key: string; observed: number; reason: Reason; note: string; learn: boolean }) {
    return this.deps.ledger.appendCabinetAdjustment({ sessionID: request.estimateID, key: request.key, observedValue: request.observed, reason: request.reason, note: request.note, learn: request.learn })
  }
  promote(candidateID: string): Factor { return this.deps.ledger.promoteCalibration(candidateID) }
  promoteValue(candidateID: string) { this.refresh(); return this.deps.ledger.promoteCabinetCandidate(candidateID) }
  learning(): Summary { return this.deps.ledger.summary() }
}

const targetOf = (component: Component): Target => {
  if (component.type === 'drawer_addon' || component.drawerCount > 0) return 'drawers'
  switch (component.componentClass) {
    case 'kitchen_run': return 'kitchen_run'
    case 'island': return 'island'
    case 'tall_cabinet_block': return 'tall_cabinet_block'
    case 'worktop_surface': return 'worktop'
    case 'logistics': return 'logistics'
    default: return 'whole_estimate'
  }
}
const basisOf = (b: Basis): BasisValue => ({ key: b.key, value: b.value, unit: unitOf(b.key), source: b.source })
