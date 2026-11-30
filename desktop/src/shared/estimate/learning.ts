// The estimator's ledger: every estimate made, every correction, the candidates that grow from similar corrections, the factors the user promoted, the offers and positions read in
// and the confirmations that turn them into anchors. It only appends; what is newer for the same id wins. The tables are the ones the Swift app keeps in alfa.sqlite (stored names stay),
// so one ledger serves both apps. The storage is behind `Tables`: the main process puts SQLite behind it, a browser preview keeps rows in memory.
import { frontPrefix, workshopPrefix } from './cabinet'
import { inflationConfidence, inflationFactor, yearIn } from './evidence'
import { type Anchor, type ComponentClass, type ComponentType, type Factor, note, type Note, type Reason, reasonWeight, type Status, type Target } from './types'

// ======== learning ========

export type Row = Record<string, string | number | null>
export interface Tables {
  /** The rows of a table in the order they were added. */
  all(table: string): Row[]
  /** The rows of a table whose column holds the value, in the order they were added: a read of its own, not of the whole table. */
  find(table: string, column: string, value: string | number): Row[]
  /** How many rows a table holds. */
  count(table: string): number
  add(table: string, row: Row): void
  /** Several adds that stand or fall together. */
  transact<T>(work: () => T): T
}

/** The tables, in the schema of the Swift app's migration `calculation`, plus the ones only this app writes (marked). */
export const schema: Record<string, string[]> = {
  estimate_sessions: ['recordID', 'createdAt', 'requestText', 'baseLowNet', 'baseMidNet', 'baseHighNet', 'laborValueNet', 'evidenceIDs', 'status'],
  estimate_session_components: ['recordID', 'sessionID', 'componentIndex', 'componentClass', 'componentType', 'adjustmentTarget', 'baseLowNet', 'baseMidNet', 'baseHighNet', 'evidenceIDs'],
  estimate_adjustments: ['recordID', 'sessionID', 'createdAt', 'percentDelta', 'euroDelta', 'adjustedMidNet', 'reason', 'target', 'status', 'note'],
  estimate_adjustment_component_targets: ['recordID', 'adjustmentID', 'sessionComponentID', 'target', 'percentDelta', 'status'],
  calibration_factor_candidates: ['recordID', 'createdAt', 'reason', 'target', 'sampleCount', 'weightedPercentDelta', 'multiplier', 'adjustmentIDs', 'status', 'note'],
  active_calibration_factors: ['recordID', 'candidateID', 'createdAt', 'reason', 'target', 'multiplier', 'weightedPercentDelta', 'sampleCount', 'status'],
  learning_audit_log: ['recordID', 'createdAt', 'entityID', 'entityTable', 'action', 'detail'],
  review_actions: ['recordID', 'createdAt', 'candidateID', 'kind', 'note'],
  carcass_session_snapshots: ['recordID', 'sessionID', 'snapshotJSON', 'createdAt'],
  carcass_adjustments: ['recordID', 'sessionID', 'createdAt', 'key', 'modelValue', 'observedValue', 'reason', 'note', 'status'],
  carcass_calibration_candidates: ['recordID', 'createdAt', 'key', 'sampleCount', 'weightedPercentDelta', 'currentValue', 'proposedValue', 'adjustmentIDs', 'status', 'note'],
  supplier_offer_sync: ['recordID', 'sourceRecordID', 'offerKind', 'netEur', 'offerStatus', 'partner', 'importedAt', 'offerDate'],
  pdf_extracted_positions: ['recordID', 'sourceFile', 'pageNumber', 'title', 'componentType', 'netPrice', 'unit', 'quantity', 'confidence', 'extractedAt'],
  // Only this app: the values of the kitchen model the user promoted from a candidate, and the estimate cards kept for the project they were made for.
  cabinet_learned_values: ['recordID', 'createdAt', 'key', 'value', 'candidateID', 'status'],
  estimate_cards: ['recordID', 'sessionID', 'projectID', 'createdAt', 'cardJSON'],
}

export type FailureCode = 'sessionNotFound' | 'candidateNotFound' | 'candidateNotPromotable' | 'recordNotFound' | 'cabinetSnapshotMissing' | 'cabinetTargetNotInSession' | 'unknownCabinetTarget'
/** A refusal of the ledger: the code names the sentence (`estimate.fail.<code>`), the arguments fill it. */
export class LearningFailure extends Error {
  constructor(readonly code: FailureCode, readonly args: string[] = []) { super(`${code} ${args.join(' ')}`) }
  get said(): Note { return note(`estimate.fail.${this.code}`, ...this.args) }
}

const outlierPercent = 25, cabinetOutlierPercent = 50, minimumSamples = 3, strongSamples = 5
const stamp = () => new Date().toISOString().replace(/\.\d+Z$/, 'Z')
const uuid = () => crypto.randomUUID().toUpperCase()
const json = (value: unknown) => JSON.stringify(value)
const list = (text: unknown): string[] => { try { const v = JSON.parse(String(text)); return Array.isArray(v) ? v.map(String) : [] } catch { return [] } }
const num = (value: unknown) => Number(value ?? 0)

/** The last row of each id, in the order the ids first appeared. */
export function latest<T extends { id: string }>(records: T[]): T[] {
  const order: string[] = []
  const found = new Map<string, T>()
  for (const record of records) { if (!found.has(record.id)) order.push(record.id); found.set(record.id, record) }
  return order.map((id) => found.get(id)!)
}

export type Session = { id: string; createdAt: string; requestText: string; baseLow: number; baseMid: number; baseHigh: number; laborValue: number; evidenceIDs: string[] }
export type SessionComponent = { id: string; sessionID: string; index: number; componentClass: ComponentClass; componentType: ComponentType; target: Target; baseMid: number }
export type Adjustment = { id: string; sessionID: string; percentDelta: number; reason: Reason; target: Target; status: Status }
export type Candidate = { id: string; createdAt: string; reason: Reason; target: Target; sampleCount: number; weightedPercentDelta: number; multiplier: number; adjustmentIDs: string[]; status: Status; note: Note }
export type CabinetTargetKey = string
export type CabinetAdjustment = { id: string; sessionID: string; key: string; modelValue: number; observedValue: number; reason: Reason; note: string; status: Status; percentDelta: number }
export type CabinetCandidate = { id: string; createdAt: string; key: string; sampleCount: number; weightedPercentDelta: number; currentValue: number; proposedValue: number; adjustmentIDs: string[]; status: Status; note: Note }
export type OfferKind = 'incoming' | 'outgoing'
export type OfferStatus = 'draft' | 'received' | 'open' | 'accepted' | 'rejected' | 'order' | 'final_invoice'
export type Offer = { sourceRecordID: string; kind: OfferKind; partner: string; date: string; netEur: number; status: OfferStatus }
export type OfferEntry = { id: string; sourceRecordID: string; offerKind: OfferKind; netEur: number; offerStatus: OfferStatus; partner: string; importedAt: string; offerDate?: string }
export type Position = { id: string; sourceFile: string; pageNumber: number; title: string; componentType: ComponentType; netPrice: number; unit: string; quantity: number; confidence: number; extractedAt: string }
export type SyncReport = { fetched: number; imported: number; skippedNoSignal: number; skippedDuplicate: number; errors: string[] }
export type Summary = { sessions: number; adjustments: number; outliers: number; candidates: Candidate[]; activeFactors: Factor[]; cabinetCandidates: CabinetCandidate[] }

/** What an offer's status teaches: a final invoice is the best proof, an accepted or ordered offer a real one; a rejected outgoing offer says what the market refused. */
export function learningReason(kind: OfferKind, status: OfferStatus): Reason | undefined {
  if (kind === 'incoming') return status === 'final_invoice' || status === 'order' ? 'final_invoice_received' : status === 'accepted' ? 'real_offer_received' : undefined
  return status === 'accepted' || status === 'order' ? 'real_offer_received' : status === 'rejected' ? 'market_price' : undefined
}
const baseConfidence = (reason: Reason) => (reason === 'final_invoice_received' ? 0.9 : reason === 'real_offer_received' ? 0.75 : 0.6)

/** The component class of a position by its type. */
export const positionClass = (type: ComponentType): ComponentClass => ({
  base_cabinet_run: 'kitchen_run', island: 'island', tall_cabinet_block: 'tall_cabinet_block', wall_cabinets: 'unknown_review', drawer_addon: 'unknown_review', stone_countertop: 'worktop_surface',
  worktop_scope: 'worktop_surface', appliance_scope: 'appliance_handling', delivery: 'logistics', installation: 'logistics', project_logistics: 'logistics', aggregate_kitchen: 'aggregate_kitchen', other: 'unknown_review',
} as Record<ComponentType, ComponentClass>)[type]

/** A target of the kitchen model by its key: a fixed value, a front's factor or a workshop's factor. Anything else is no target. */
export const cabinetTargetKnown = (key: string) =>
  ['fixkosten_sockel', 'variabel_pro_korpus', 'montage_stundensatz_default', 'schub_holz_eur', 'schub_legrabox_eur', 'anfahrt_pro_km'].includes(key) || key.startsWith(frontPrefix) || key.startsWith(workshopPrefix)

const weightedPercent = (samples: { percent: number; weight: number }[]) => samples.reduce((sum, s) => sum + s.percent * s.weight, 0) / Math.max(samples.reduce((sum, s) => sum + s.weight, 0), 0.01)
const candidateStatus = (count: number): Status => (count >= strongSamples ? 'strong_candidate' : 'candidate')

export class Ledger {
  constructor(private readonly tables: Tables) {}

  private audit(entityID: string, table: string, action: string, detail = '') {
    this.tables.add('learning_audit_log', { recordID: uuid(), createdAt: stamp(), entityID, entityTable: table, action, detail })
  }

  // ------------------------------------------------------------------------------------------------------------------------------ reading
  sessions(): Session[] {
    return this.tables.all('estimate_sessions').map((r) => ({ id: String(r.recordID), createdAt: String(r.createdAt), requestText: String(r.requestText), baseLow: num(r.baseLowNet), baseMid: num(r.baseMidNet), baseHigh: num(r.baseHighNet), laborValue: num(r.laborValueNet), evidenceIDs: list(r.evidenceIDs) }))
  }
  private components(): SessionComponent[] {
    return this.tables.all('estimate_session_components').map((r) => ({ id: String(r.recordID), sessionID: String(r.sessionID), index: num(r.componentIndex), componentClass: r.componentClass as ComponentClass, componentType: r.componentType as ComponentType, target: r.adjustmentTarget as Target, baseMid: num(r.baseMidNet) }))
  }
  private adjustments(): Adjustment[] {
    return this.tables.all('estimate_adjustments').map((r) => ({ id: String(r.recordID), sessionID: String(r.sessionID), percentDelta: num(r.percentDelta), reason: r.reason as Reason, target: r.target as Target, status: r.status as Status }))
  }
  private candidates(): Candidate[] {
    return this.tables.all('calibration_factor_candidates').map((r) => ({ id: String(r.recordID), createdAt: String(r.createdAt), reason: r.reason as Reason, target: r.target as Target, sampleCount: num(r.sampleCount), weightedPercentDelta: num(r.weightedPercentDelta), multiplier: num(r.multiplier), adjustmentIDs: list(r.adjustmentIDs), status: r.status as Status, note: noteOf(r.note) }))
  }
  private factors(): Factor[] {
    return this.tables.all('active_calibration_factors').map((r) => ({ id: String(r.recordID), candidateID: String(r.candidateID), createdAt: String(r.createdAt), reason: r.reason as Reason, target: r.target as Target, multiplier: num(r.multiplier), weightedPercentDelta: num(r.weightedPercentDelta), sampleCount: num(r.sampleCount), status: r.status as Status }))
  }
  private cabinetAdjustments(): CabinetAdjustment[] {
    return this.tables.all('carcass_adjustments').map((r) => ({ id: String(r.recordID), sessionID: String(r.sessionID), key: String(r.key), modelValue: num(r.modelValue), observedValue: num(r.observedValue), reason: r.reason as Reason, note: String(r.note), status: r.status as Status, percentDelta: num(r.modelValue) === 0 ? 0 : ((num(r.observedValue) - num(r.modelValue)) / num(r.modelValue)) * 100 })).filter((a) => cabinetTargetKnown(a.key))
  }
  private cabinetCandidates(): CabinetCandidate[] {
    return this.tables.all('carcass_calibration_candidates').map((r) => ({ id: String(r.recordID), createdAt: String(r.createdAt), key: String(r.key), sampleCount: num(r.sampleCount), weightedPercentDelta: num(r.weightedPercentDelta), currentValue: num(r.currentValue), proposedValue: num(r.proposedValue), adjustmentIDs: list(r.adjustmentIDs), status: r.status as Status, note: noteOf(r.note) }))
  }
  private offerEntries(): OfferEntry[] {
    return this.tables.all('supplier_offer_sync').map((r) => ({ id: String(r.recordID), sourceRecordID: String(r.sourceRecordID), offerKind: r.offerKind as OfferKind, netEur: num(r.netEur), offerStatus: r.offerStatus as OfferStatus, partner: String(r.partner), importedAt: String(r.importedAt), offerDate: r.offerDate === null || r.offerDate === undefined ? undefined : String(r.offerDate) }))
  }
  private positions(): Position[] {
    return this.tables.all('pdf_extracted_positions').map((r) => ({ id: String(r.recordID), sourceFile: String(r.sourceFile), pageNumber: num(r.pageNumber), title: String(r.title), componentType: r.componentType as ComponentType, netPrice: num(r.netPrice), unit: String(r.unit), quantity: num(r.quantity), confidence: num(r.confidence), extractedAt: String(r.extractedAt) }))
  }
  private confirmedIDs(): Set<string> {
    return new Set(this.tables.find('review_actions', 'kind', 'releaseAsActiveAnchor').map((r) => String(r.candidateID)))
  }

  activeFactors(): Factor[] { return latest(this.factors()).filter((f) => f.status === 'active') }
  /** The values of the kitchen model the user promoted, the newest per key. */
  learnedValues(): Record<string, number> {
    const last = new Map<string, Row>()
    for (const row of this.tables.all('cabinet_learned_values')) last.set(String(row.key), row)
    return Object.fromEntries([...last.values()].filter((r) => r.status === 'active').map((r) => [String(r.key), num(r.value)]))
  }
  summary(): Summary {
    const adjustments = this.adjustments()
    return {
      sessions: this.tables.count('estimate_sessions'), adjustments: adjustments.length, outliers: adjustments.filter((a) => a.status === 'review_outlier').length,
      candidates: latest(this.candidates()), activeFactors: this.activeFactors(), cabinetCandidates: latest(this.cabinetCandidates()),
    }
  }

  // ------------------------------------------------------------------------------------------------------------------------------ sessions
  saveSession(made: { requestText: string; baseLow: number; baseMid: number; baseHigh: number; laborValue: number; evidenceIDs: string[]; lines: { componentClass: ComponentClass; componentType: ComponentType; target: Target; low: number; mid: number; high: number; evidenceIDs: string[] }[] }): Session {
    const session: Session = { id: uuid(), createdAt: stamp(), requestText: made.requestText, baseLow: made.baseLow, baseMid: made.baseMid, baseHigh: made.baseHigh, laborValue: made.laborValue, evidenceIDs: made.evidenceIDs }
    this.tables.transact(() => {
      this.tables.add('estimate_sessions', { recordID: session.id, createdAt: session.createdAt, requestText: session.requestText, baseLowNet: String(session.baseLow), baseMidNet: String(session.baseMid), baseHighNet: String(session.baseHigh), laborValueNet: String(session.laborValue), evidenceIDs: json(session.evidenceIDs), status: 'active' })
      made.lines.forEach((line, index) => this.tables.add('estimate_session_components', { recordID: uuid(), sessionID: session.id, componentIndex: index, componentClass: line.componentClass, componentType: line.componentType, adjustmentTarget: line.target, baseLowNet: String(line.low), baseMidNet: String(line.mid), baseHighNet: String(line.high), evidenceIDs: json(line.evidenceIDs) }))
      this.audit(session.id, 'estimate_sessions', 'created')
    })
    return session
  }
  saveCabinetSnapshot(sessionID: string, snapshot: Record<string, number>) {
    this.tables.add('carcass_session_snapshots', { recordID: uuid(), sessionID, snapshotJSON: json(snapshot), createdAt: stamp() })
  }
  /** Keeps an estimate: the session, the kitchen model's snapshot (when it has one) and the card, in one transaction: all of it or none. Answers the card with the session's id. */
  keepEstimate<C extends object>(made: Parameters<Ledger['saveSession']>[0], projectID: string, card: C, snapshot?: Record<string, number>): C & { estimateID: string } {
    return this.tables.transact(() => {
      const session = this.saveSession(made)
      if (snapshot) this.saveCabinetSnapshot(session.id, snapshot)
      const kept = { ...card, estimateID: session.id }
      this.saveCard(session.id, projectID, kept)
      return kept
    })
  }
  /** The estimate card kept for a project (the card as the page shows it). */
  saveCard(sessionID: string, projectID: string, card: unknown) {
    this.tables.add('estimate_cards', { recordID: uuid(), sessionID, projectID, createdAt: stamp(), cardJSON: json(card) })
  }
  cardOfSession(sessionID: string): unknown {
    const row = this.tables.find('estimate_cards', 'sessionID', sessionID).pop()
    return row ? JSON.parse(String(row.cardJSON)) : undefined
  }
  cardsOf(projectID: string): { sessionID: string; createdAt: string; card: unknown }[] {
    return this.tables.find('estimate_cards', 'projectID', projectID).map((r) => ({ sessionID: String(r.sessionID), createdAt: String(r.createdAt), card: JSON.parse(String(r.cardJSON)) })).reverse()
  }

  // ------------------------------------------------------------------------------------------------------------------------------ corrections
  /** A correction of the whole estimate or of one kind of part, by a percentage or by an amount. A correction beyond 25 % is held back for review; one the user does not want learned is kept but inactive. */
  appendAdjustment(a: { sessionID: string; percentDelta: number; euroDelta?: number; reason: Reason; target: Target; learn: boolean; note: string }): Adjustment {
    return this.tables.transact(() => {
      const session = this.sessions().filter((s) => s.id === a.sessionID).pop()
      if (!session) throw new LearningFailure('sessionNotFound', [a.sessionID])
      let basis = session.baseMid
      if (a.target !== 'whole_estimate') {
        const sum = this.components().filter((c) => c.sessionID === session.id && c.target === a.target).reduce((total, c) => total + c.baseMid, 0)
        if (sum > 0) basis = sum
      }
      const adjustedMid = a.euroDelta !== undefined ? basis + a.euroDelta : basis * (1 + a.percentDelta / 100)
      const percent = basis === 0 ? a.percentDelta : ((adjustedMid - basis) / basis) * 100
      const status: Status = Math.abs(percent) > outlierPercent ? 'review_outlier' : a.learn ? 'active' : 'inactive'
      const adjustment: Adjustment = { id: uuid(), sessionID: a.sessionID, percentDelta: percent, reason: a.reason, target: a.target, status }
      this.tables.add('estimate_adjustments', { recordID: adjustment.id, sessionID: a.sessionID, createdAt: stamp(), percentDelta: percent, euroDelta: a.euroDelta === undefined ? null : String(a.euroDelta), adjustedMidNet: String(adjustedMid), reason: a.reason, target: a.target, status, note: a.note })
      const matching = this.components().filter((c) => c.sessionID === a.sessionID && (a.target === 'whole_estimate' || c.target === a.target))
      for (const component of matching.length ? matching : [undefined])
        this.tables.add('estimate_adjustment_component_targets', { recordID: uuid(), adjustmentID: adjustment.id, sessionComponentID: component?.id ?? null, target: a.target, percentDelta: percent, status })
      this.audit(adjustment.id, 'estimate_adjustments', a.learn ? 'learning_saved' : 'estimate_adjusted', status)
      if (a.learn) this.regenerateCandidate(a.reason, a.target)
      return adjustment
    })
  }
  private regenerateCandidate(reason: Reason, target: Target) {
    const similar = this.adjustments().filter((x) => x.reason === reason && x.target === target && x.status === 'active' && Math.abs(x.percentDelta) <= outlierPercent)
    if (similar.length < minimumSamples) return
    const weighted = weightedPercent(similar.map((x) => ({ percent: x.percentDelta, weight: reasonWeight(x.reason) })))
    const status = candidateStatus(similar.length)
    const id = `CAL-${reason}-${target}`
    this.tables.add('calibration_factor_candidates', { recordID: id, createdAt: stamp(), reason, target, sampleCount: similar.length, weightedPercentDelta: weighted, multiplier: String(1 + weighted / 100), adjustmentIDs: json(similar.map((x) => x.id)), status, note: json(note('estimate.note.candidate', String(similar.length))) })
    this.audit(id, 'calibration_factor_candidates', status, String(similar.length))
  }
  /** Makes a candidate an active factor; an earlier factor of the same candidate is superseded. */
  promoteCalibration(candidateID: string): Factor {
    return this.tables.transact(() => {
      const candidate = latest(this.candidates()).find((c) => c.id === candidateID)
      if (!candidate) throw new LearningFailure('candidateNotFound', [candidateID])
      if (candidate.status !== 'candidate' && candidate.status !== 'strong_candidate') throw new LearningFailure('candidateNotPromotable', [candidateID])
      for (const earlier of latest(this.factors())) if (earlier.candidateID === candidate.id && earlier.status === 'active') this.addFactor({ ...earlier, status: 'superseded' })
      const factor: Factor = { id: uuid(), candidateID: candidate.id, createdAt: stamp(), reason: candidate.reason, target: candidate.target, multiplier: candidate.multiplier, weightedPercentDelta: candidate.weightedPercentDelta, sampleCount: candidate.sampleCount, status: 'active' }
      this.addFactor(factor)
      this.tables.add('calibration_factor_candidates', { recordID: candidate.id, createdAt: stamp(), reason: candidate.reason, target: candidate.target, sampleCount: candidate.sampleCount, weightedPercentDelta: candidate.weightedPercentDelta, multiplier: String(candidate.multiplier), adjustmentIDs: json(candidate.adjustmentIDs), status: 'promoted', note: json(note('estimate.note.promoted', factor.id)) })
      this.audit(factor.id, 'active_calibration_factors', 'promoted', candidate.id)
      return factor
    })
  }
  private addFactor(f: Factor) {
    this.tables.add('active_calibration_factors', { recordID: f.id, candidateID: f.candidateID, createdAt: f.createdAt, reason: f.reason, target: f.target, multiplier: String(f.multiplier), weightedPercentDelta: f.weightedPercentDelta, sampleCount: f.sampleCount, status: f.status })
  }

  /** A correction of one value of the kitchen model, against the value that estimate used. */
  appendCabinetAdjustment(a: { sessionID: string; key: string; observedValue: number; reason: Reason; note: string; learn: boolean }): CabinetAdjustment {
    if (!cabinetTargetKnown(a.key)) throw new LearningFailure('unknownCabinetTarget', [a.key])
    return this.tables.transact(() => {
      const row = this.tables.find('carcass_session_snapshots', 'sessionID', a.sessionID)[0]
      if (!row) throw new LearningFailure('cabinetSnapshotMissing', [a.sessionID])
      const snapshot = JSON.parse(String(row.snapshotJSON)) as Record<string, number>
      const modelValue = snapshot[a.key]
      if (modelValue === undefined) throw new LearningFailure('cabinetTargetNotInSession', [a.key, a.sessionID])
      const percentDelta = modelValue === 0 ? 0 : ((a.observedValue - modelValue) / modelValue) * 100
      const status: Status = Math.abs(percentDelta) > cabinetOutlierPercent ? 'review_outlier' : a.learn ? 'active' : 'inactive'
      const adjustment: CabinetAdjustment = { id: uuid(), sessionID: a.sessionID, key: a.key, modelValue, observedValue: a.observedValue, reason: a.reason, note: a.note, status, percentDelta }
      this.tables.add('carcass_adjustments', { recordID: adjustment.id, sessionID: a.sessionID, createdAt: stamp(), key: a.key, modelValue, observedValue: a.observedValue, reason: a.reason, note: a.note, status })
      this.audit(adjustment.id, 'carcass_adjustments', a.learn ? 'learning_saved' : 'estimate_adjusted', a.key)
      if (a.learn) this.regenerateCabinetCandidate(a.key)
      return adjustment
    })
  }
  private regenerateCabinetCandidate(key: string) {
    const similar = this.cabinetAdjustments().filter((x) => x.key === key && x.status === 'active' && Math.abs(x.percentDelta) <= cabinetOutlierPercent)
    if (similar.length < minimumSamples) return
    const weighted = weightedPercent(similar.map((x) => ({ percent: x.percentDelta, weight: reasonWeight(x.reason) })))
    const status = candidateStatus(similar.length)
    const current = similar[similar.length - 1].modelValue
    const id = `CARCASS-CAL-${key}`
    this.tables.add('carcass_calibration_candidates', { recordID: id, createdAt: stamp(), key, sampleCount: similar.length, weightedPercentDelta: weighted, currentValue: current, proposedValue: current * (1 + weighted / 100), adjustmentIDs: json(similar.map((x) => x.id)), status, note: json(note('estimate.note.cabinetCandidate', String(similar.length), key)) })
    this.audit(id, 'carcass_calibration_candidates', status, String(similar.length))
  }
  /** Makes the proposed value of a kitchen-model candidate the value the estimator uses from now on (above the company's own). */
  promoteCabinetCandidate(candidateID: string): { key: string; value: number } {
    return this.tables.transact(() => {
      const candidate = latest(this.cabinetCandidates()).find((c) => c.id === candidateID)
      if (!candidate) throw new LearningFailure('candidateNotFound', [candidateID])
      if (candidate.status !== 'candidate' && candidate.status !== 'strong_candidate') throw new LearningFailure('candidateNotPromotable', [candidateID])
      this.tables.add('cabinet_learned_values', { recordID: uuid(), createdAt: stamp(), key: candidate.key, value: candidate.proposedValue, candidateID: candidate.id, status: 'active' })
      this.tables.add('carcass_calibration_candidates', { recordID: candidate.id, createdAt: stamp(), key: candidate.key, sampleCount: candidate.sampleCount, weightedPercentDelta: candidate.weightedPercentDelta, currentValue: candidate.currentValue, proposedValue: candidate.proposedValue, adjustmentIDs: json(candidate.adjustmentIDs), status: 'promoted', note: json(note('estimate.note.cabinetPromoted', candidate.key)) })
      this.audit(candidate.id, 'carcass_calibration_candidates', 'promoted', candidate.key)
      return { key: candidate.key, value: candidate.proposedValue }
    })
  }
  /** Takes a promoted value back: the model falls back to the layer below. */
  withdrawLearnedValue(key: string) {
    this.tables.add('cabinet_learned_values', { recordID: uuid(), createdAt: stamp(), key, value: 0, candidateID: '', status: 'withdrawn' })
    this.audit(key, 'cabinet_learned_values', 'withdrawn')
  }

  // ------------------------------------------------------------------------------------------------------------------------------ offers and positions
  /** Takes in the incoming offers whose status teaches something; each source record once. Nothing becomes an anchor before it is confirmed. */
  syncOffers(offers: Offer[]): SyncReport {
    const report: SyncReport = { fetched: offers.length, imported: 0, skippedNoSignal: 0, skippedDuplicate: 0, errors: [] }
    for (const offer of offers) {
      if (offer.kind !== 'incoming' || learningReason(offer.kind, offer.status) === undefined) { report.skippedNoSignal++; continue }
      try {
        if (this.offerEntries().some((e) => e.sourceRecordID === offer.sourceRecordID)) { report.skippedDuplicate++; continue }
        const id = uuid()
        this.tables.transact(() => {
          this.tables.add('supplier_offer_sync', { recordID: id, sourceRecordID: offer.sourceRecordID, offerKind: offer.kind, netEur: String(offer.netEur), offerStatus: offer.status, partner: offer.partner, importedAt: stamp(), offerDate: offer.date || null })
          this.audit(id, 'supplier_offer_sync', 'offer_imported', offer.partner)
        })
        report.imported++
      } catch (error) { report.errors.push(`${offer.sourceRecordID}: ${String((error as Error).message ?? error)}`) }
    }
    return report
  }
  private confirm(table: 'supplier_offer_sync' | 'pdf_extracted_positions', recordID: string, known: boolean, action: string, text: string) {
    if (!known) throw new LearningFailure('recordNotFound', [recordID])
    this.tables.transact(() => {
      this.tables.add('review_actions', { recordID: uuid(), createdAt: stamp(), candidateID: recordID, kind: 'releaseAsActiveAnchor', note: text })
      this.audit(recordID, table, action, text)
    })
  }
  confirmOffer(sourceRecordID: string, text = '') { this.confirm('supplier_offer_sync', sourceRecordID, this.offerEntries().some((e) => e.sourceRecordID === sourceRecordID), 'offer_confirmed', text) }
  pendingOffers(): OfferEntry[] { const done = this.confirmedIDs(); return this.offerEntries().filter((e) => !done.has(e.sourceRecordID)) }
  confirmedOffers(): OfferEntry[] { const done = this.confirmedIDs(); return this.offerEntries().filter((e) => done.has(e.sourceRecordID)) }
  /** Takes in positions read from an offer; each position id once. */
  importPositions(positions: Position[]): { imported: number; skippedDuplicate: number } {
    let imported = 0, skipped = 0
    // The positions already there are read once, not once per position.
    const known = new Set(this.positions().map((p) => p.id))
    for (const position of positions) {
      if (known.has(position.id)) { skipped++; continue }
      known.add(position.id)
      this.tables.transact(() => {
        this.tables.add('pdf_extracted_positions', { recordID: position.id, sourceFile: position.sourceFile, pageNumber: position.pageNumber, title: position.title, componentType: position.componentType, netPrice: String(position.netPrice), unit: position.unit, quantity: position.quantity, confidence: position.confidence, extractedAt: position.extractedAt })
        this.audit(position.id, 'pdf_extracted_positions', 'pdf_extracted', position.sourceFile)
      })
      imported++
    }
    return { imported, skippedDuplicate: skipped }
  }
  pendingPositions(): Position[] { const done = this.confirmedIDs(); return this.positions().filter((p) => !done.has(p.id)) }
  confirmedPositions(): Position[] { const done = this.confirmedIDs(); return this.positions().filter((p) => done.has(p.id)) }
  confirmPosition(recordID: string, text = '') { this.confirm('pdf_extracted_positions', recordID, this.positions().some((p) => p.id === recordID), 'pdf_confirmed', text) }

  /** The confirmed incoming offers as anchors: what they cost then, grown to today by the inflation of the years between, trusted less the older they are. */
  learnedAnchors(referenceYear: number): Anchor[] {
    return this.confirmedOffers().flatMap((entry) => {
      const reason = learningReason(entry.offerKind, entry.offerStatus)
      if (!(entry.netEur > 0) || reason === undefined) return []
      const year = yearIn(entry.offerDate)
      const present = entry.netEur * inflationFactor(year, referenceYear)
      const confidence = baseConfidence(reason) * inflationConfidence(year, referenceYear)
      return [{
        candidateID: `LEARNED-${entry.sourceRecordID}`, sourceFile: 'supplier_offers', page: 0, project: '', component: entry.partner, trade: reason, priceNetGuess: present, confidence, proposedStatus: 'release_candidate', decisionScore: confidence,
        title: entry.partner, evidenceQuote: [entry.partner, year === undefined ? '-' : String(year), String(present)].join(' · '), carryforwardRuleStatus: '', ruleNotes: '', componentClass: 'aggregate_kitchen' as const, sourceKind: 'pdf_offer' as const, equipmentDensity: 'unknown' as const,
      }]
    })
  }
  /** The confirmed positions as anchors, trusted a little less than the offer they were read from. */
  positionAnchors(): Anchor[] {
    return this.confirmedPositions().filter((p) => p.netPrice > 0).map((p) => ({
      candidateID: p.id, sourceFile: p.sourceFile, page: p.pageNumber, project: '', component: p.title, trade: 'pdf_extraction', priceNetGuess: p.netPrice, confidence: Math.min(1, Math.max(0, p.confidence)) * 0.85, proposedStatus: 'release_pdf_confirmed',
      decisionScore: p.confidence * 0.85, title: p.title, evidenceQuote: [p.title, p.sourceFile, String(p.pageNumber)].join(' · '), carryforwardRuleStatus: '', ruleNotes: 'pdf_extraction_local', componentClass: positionClass(p.componentType), sourceKind: 'pdf_offer' as const, equipmentDensity: 'unknown' as const,
    }))
  }
}

/** A stored note as it reads today: the old stored words (`calc.`, `carcass`) are translated on read. */
function noteOf(text: unknown): Note {
  const current = (stored: string) => {
    const key = stored.startsWith('calc.') ? 'estimate' + stored.slice(4) : stored
    return key.startsWith('estimate.') ? key.replaceAll('carcass', 'cabinet').replaceAll('Carcass', 'Cabinet') : key
  }
  try {
    const v = JSON.parse(String(text)) as Note
    const key = current(String(v.key))
    const args = (v.arguments ?? []).map(String).map(current)
    return key.startsWith('estimate.hint.excluded.') ? { key: 'estimate.hint.excluded', arguments: ['estimate.exclude.' + key.slice('estimate.hint.excluded.'.length)] } : { key, arguments: args }
  } catch { return note('') }
}

// ======== The ledger in memory ========

// The ledger's tables in memory: what a browser preview and a check keep while the page lives.

export function memoryTables(): Tables {
  const rows = new Map<string, Row[]>()
  return {
    all: (table) => [...(rows.get(table) ?? [])],
    find: (table, column, value) => (rows.get(table) ?? []).filter((row) => row[column] === value),
    count: (table) => (rows.get(table) ?? []).length,
    add: (table, row) => void rows.set(table, [...(rows.get(table) ?? []), { ...row }]),
    transact: (work) => work(),
  }
}
