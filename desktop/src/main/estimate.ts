// The estimator in the main process: the ledger on the Swift app's alfa.sqlite (the tables of its migration `calculation`), the company's own values and anchors read from Airtable
// through the connection the user set up, and the one estimator the page and the assistant both call. The engine itself is shared code (src/shared/estimate).
import type { DatabaseSync } from 'node:sqlite'
import path from 'node:path'
import { app } from 'electron'
import connectorTexts from '../../../Resources/connector.localizable.json'
import estimateTexts from '../../../Resources/estimate.localizable.json'
import pack from '../../../Resources/estimate_pack.json'
import type { AirtableRecord, ConnectorReply } from '../shared/connector_record'
import { Estimator, type Card, type Deps, type Loaded } from '../shared/estimate/engine'
import { anchorFromRow } from '../shared/estimate/evidence'
import { answer } from '../shared/estimate/calls'
import { Ledger, schema, type Offer, type OfferStatus, type Row, type Tables } from '../shared/estimate/learning'
import { note, noteText, type Note } from '../shared/estimate/notes'
import { readPack } from '../shared/estimate/pack'
import { decimal } from '../shared/estimate/parse'
import type { Anchor } from '../shared/estimate/types'
import { value as company } from './connectors/company'
import * as registry from './connectors/registry'
import { hasTable, open, support, transaction } from './sqlite'

export const estimatePack = readPack(pack)
const file = () => path.join(support, 'alfa.sqlite')

type Entry = { de: string; en: string }
const texts = { ...(estimateTexts.keys as unknown as Record<string, Entry>), ...(connectorTexts.keys as unknown as Record<string, Entry>) }
const languageOf = () => (app.getLocale().slice(0, 2) === 'en' ? 'en' : 'de')

/** A key of Resources as a sentence in the given language. */
export const lookupIn = (language: 'de' | 'en') => (key: string) => {
  const entry = texts[key]
  return entry ? entry[language] ?? entry.de : undefined
}
/** A note as a sentence. */
export const sentence = (value: Note, language: 'de' | 'en' = languageOf()) => noteText(value, lookupIn(language))

// ---------------------------------------------------------------------------------------------------------------------------------- storage

const integers = new Set(['componentIndex', 'sampleCount', 'pageNumber'])
const reals = new Set(['percentDelta', 'weightedPercentDelta', 'modelValue', 'observedValue', 'currentValue', 'proposedValue', 'quantity', 'confidence', 'value'])
const nullable = new Set(['euroDelta', 'sessionComponentID', 'offerDate'])
/** The columns Swift's migration `calculation` indexes (`.indexed()`), by table; GRDB names the index `<table>_on_<column>`. */
const indexed: Record<string, string[]> = {
  estimate_sessions: ['recordID'],
  estimate_session_components: ['recordID', 'sessionID'],
  estimate_adjustments: ['recordID', 'sessionID'],
  estimate_adjustment_component_targets: ['recordID', 'adjustmentID'],
  calibration_factor_candidates: ['recordID'],
  active_calibration_factors: ['recordID'],
  learning_audit_log: ['entityID'],
  review_actions: ['candidateID'],
  carcass_session_snapshots: ['recordID'],
  carcass_adjustments: ['recordID', 'sessionID', 'key'],
  carcass_calibration_candidates: ['recordID'],
}
/** Where this app reads by one column (the cards, the snapshots, the confirmations): the tables only this app writes get an index for it too. */
const alsoIndexed: Record<string, string[]> = { estimate_cards: ['sessionID', 'projectID'], cabinet_learned_values: ['key'] }
const unique: Record<string, Record<string, string>> = {
  carcass_session_snapshots: { sessionID: 'UNIQUE' },
  supplier_offer_sync: { sourceRecordID: 'UNIQUE' },
  pdf_extracted_positions: { recordID: 'UNIQUE ON CONFLICT IGNORE' },
}

/** The tables of the ledger, made when they are missing, in the schema of the Swift app's migration (which is then marked as done, so the Swift app does not make them again). */
function ensure(db: DatabaseSync) {
  const fresh = !hasTable(db, 'estimate_sessions')
  for (const [table, columns] of Object.entries(schema)) {
    if (hasTable(db, table)) continue
    const definitions = columns.map((column) => `${column} ${integers.has(column) ? 'INTEGER' : reals.has(column) ? 'DOUBLE' : 'TEXT'} ${nullable.has(column) ? '' : 'NOT NULL'} ${unique[table]?.[column] ?? ''}`.replace(/\s+/g, ' ').trim())
    db.exec(`CREATE TABLE ${table} (pk INTEGER PRIMARY KEY AUTOINCREMENT, ${definitions.join(', ')})`)
    for (const column of [...(indexed[table] ?? []), ...(alsoIndexed[table] ?? [])]) db.exec(`CREATE INDEX ${table}_on_${column} ON ${table}(${column})`)
  }
  if (fresh) {
    db.exec('CREATE TABLE IF NOT EXISTS grdb_migrations (identifier TEXT NOT NULL PRIMARY KEY)')
    db.prepare('insert or ignore into grdb_migrations (identifier) values (?)').run('calculation')
  }
}

function insert(db: DatabaseSync, table: string, row: Row) {
  const columns = schema[table]
  db.prepare(`insert into ${table} (${columns.join(', ')}) values (${columns.map(() => '?').join(', ')})`).run(...columns.map((column) => row[column] ?? null))
}

/** Reads once from the ledger's file: what a missing file or table gives is `empty`. */
function reading<T>(empty: T, work: (db: DatabaseSync) => T, table: string): T {
  const db = open(file())
  if (!db) return empty
  try { return hasTable(db, table) ? work(db) : empty } finally { db.close() }
}

/** The ledger's tables on alfa.sqlite. Several adds inside `transact` are one immediate transaction. */
export function sqliteTables(): Tables {
  let current: DatabaseSync | undefined
  return {
    all(table) {
      if (current) return current.prepare(`select * from ${table} order by pk`).all() as Row[]
      return reading([] as Row[], (db) => (db.prepare(`select * from ${table} order by pk`).all() as Row[]), table)
    },
    find(table, column, value) {
      if (!schema[table]?.includes(column)) throw new Error(`no column ${column} in ${table}`)
      const select = (db: DatabaseSync) => db.prepare(`select * from ${table} where ${column} = ? order by pk`).all(value) as Row[]
      if (current) return select(current)
      return reading([] as Row[], select, table)
    },
    count(table) {
      const count = (db: DatabaseSync) => (db.prepare(`select count(*) as n from ${table}`).get() as { n: number }).n
      if (current) return count(current)
      return reading(0, count, table)
    },
    add(table, row) {
      if (current) return insert(current, table, row)
      transaction(file(), (db) => { ensure(db); insert(db, table, row) }, true)
    },
    transact(work) {
      if (current) return work()
      return transaction(file(), (db) => {
        ensure(db)
        current = db
        try { return work() } finally { current = undefined }
      }, true)
    },
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- the company's tables

const plain = (value: unknown): string => (Array.isArray(value) ? plain(value[0]) : value === null || value === undefined ? '' : typeof value === 'object' ? '' : String(value))

/** A failure of a connection as the sentence the user reads. */
function failureNote(error: { key: string; args: string[] }): Note {
  const text = lookupIn(languageOf())(error.key) ?? error.key
  return note('estimate.setup.failed', error.args.reduce((made, arg, index) => made.replaceAll(`{${index + 1}}`, arg), text))
}

/** The rows of one of the company's Airtable tables: not set (no base or table named), the rows, or the reason the load failed. */
async function rows(baseKey: string, tableKey: string): Promise<Loaded<AirtableRecord[]>> {
  const [base, table] = [company(baseKey), company(tableKey)]
  if (!base || !table) return { state: 'notSet' }
  const reply = (await registry.call('airtable', 'records', [base, table])) as ConnectorReply<AirtableRecord[]>
  return 'error' in reply ? { state: 'failed', failure: failureNote(reply.error) } : { state: 'loaded', value: reply.value }
}

const parameterRows = () => rows('airtable.base.estimation_model', 'airtable.table.estimation_model')

async function loadParameters(): Promise<Loaded<Record<string, number>>> {
  const loaded = await parameterRows()
  if (loaded.state !== 'loaded') return loaded
  const { key, value } = estimatePack.source.parameters
  const values: Record<string, number> = {}
  for (const record of loaded.value) {
    const name = plain(record.fields[key]).trim()
    const raw = record.fields[value]
    const number = typeof raw === 'number' ? raw : decimal(plain(raw))
    if (name && number !== undefined && Number.isFinite(number)) values[name] = number
  }
  // A table that holds no value at all says nothing the estimator can use: the pack's numbers stay, and the card says the company's table gave none.
  return Object.keys(values).length ? { state: 'loaded', value: values } : { state: 'failed', failure: note('estimate.setup.empty') }
}

let corpusCache: Anchor[] | undefined
async function loadCorpus(): Promise<Loaded<Anchor[]>> {
  if (corpusCache) return { state: 'loaded', value: corpusCache }
  const loaded = await rows('airtable.base.estimation_model', 'airtable.table.price_anchors')
  if (loaded.state !== 'loaded') return loaded
  const anchors = loaded.value.flatMap((record) => {
    const row = Object.fromEntries(Object.entries(record.fields).map(([name, value]) => [name, plain(value)]))
    const anchor = anchorFromRow(row, estimatePack, estimatePack.source.anchors)
    return anchor ? [anchor] : []
  })
  if (anchors.length) corpusCache = anchors
  return { state: 'loaded', value: anchors }
}

// ---------------------------------------------------------------------------------------------------------------------------------- the estimator

const ledger = new Ledger(sqliteTables())
const deps: Deps = { pack: estimatePack, ledger, company: loadParameters, corpus: loadCorpus, referenceYear: () => new Date().getFullYear() }
export const estimator = new Estimator(deps)
export const theLedger = ledger

/** Reads the company's values and anchors again with the next estimate. */
export function refresh() {
  corpusCache = undefined
  estimator.refresh()
}

/** The incoming offers of the company's table, as the ledger takes them in. A status column the pack names says what an offer taught; without one every offer is only received, which teaches nothing. */
async function loadOffers(): Promise<Loaded<Offer[]>> {
  const loaded = await rows('airtable.base.incoming_offers', 'airtable.table.incoming_offers')
  if (loaded.state !== 'loaded') return loaded
  const { columns, incomingWords } = estimatePack.source.offers
  const statuses: OfferStatus[] = ['draft', 'received', 'open', 'accepted', 'rejected', 'order', 'final_invoice']
  const offers = loaded.value.flatMap((record): Offer[] => {
    const direction = plain(record.fields[columns.direction]).trim().toLowerCase()
    const partner = plain(record.fields[columns.partner]).trim()
    if (!partner) return []
    const raw = record.fields[columns.net]
    const status = plain(record.fields[columns.status]).trim().toLowerCase() as OfferStatus
    return [{
      sourceRecordID: record.id, kind: incomingWords.includes(direction) ? 'incoming' : 'outgoing', partner, date: plain(record.fields[columns.date]),
      netEur: typeof raw === 'number' ? raw : decimal(plain(raw)) ?? 0, status: statuses.includes(status) ? status : 'received',
    }]
  })
  return { state: 'loaded', value: offers }
}

// ---------------------------------------------------------------------------------------------------------------------------------- the page's calls

/** What the page can ask: one call with an op and its arguments. */
export const run = (op: string, args?: unknown) => answer(estimator, ledger, { offers: loadOffers, refresh, failure: (value) => sentence(value) }, op, args)

type Handle = (channel: string, work: (event: Electron.IpcMainInvokeEvent, ...args: any[]) => unknown) => void
export const install = (handle: Handle) => handle('estimate', (_event, op: string, args: unknown) => run(op, args))

export type { Card }
