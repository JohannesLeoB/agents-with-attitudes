// Reads and writes the Stash the Swift app keeps: DIYStash/datasets.json, one SwiftData (Core Data SQLite) store per dataset
// and the packs in alfa_os/packs. Column names are not known in advance: every property is looked up in PRAGMA table_info,
// first as Z + PROPERTY, then as Z + ORIGINALNAME, and what maps to neither is reported, never an error.
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { DatabaseSync } from 'node:sqlite'

const root = path.join(os.homedir(), 'Library/Application Support/DIYStash')
const packsRoot = path.join(os.homedir(), 'Library/Application Support/alfa_os/packs')
const mainDataset = { id: 'main', name: 'DIY Stash', mark: 'DS', store: 'DIYStash.store', packs: [] as string[] }
/** Core Data counts seconds from 2001-01-01. */
const coreDataEpoch = 978307200

type Kind = 'text' | 'int' | 'real'
/** One Item property: the Swift name, its German originalName, the export column and the pack role (SourceRole). */
type Prop = { key: string; original?: string; column: string; role?: string; kind: Kind }
const PROPS: Prop[] = [
  { key: 'position', original: 'pos', column: 'Pos', kind: 'int' },
  { key: 'container', column: 'Container', role: 'place', kind: 'text' },
  { key: 'mainCategory', original: 'hauptkategorie', column: 'Hauptkategorie', role: 'group', kind: 'text' },
  { key: 'subcategory', original: 'unterkategorie', column: 'Unterkategorie', role: 'subgroup', kind: 'text' },
  { key: 'name', original: 'bezeichnung', column: 'Artikelbezeichnung', role: 'title', kind: 'text' },
  { key: 'quantity', original: 'menge', column: 'Menge', role: 'quantity', kind: 'int' },
  { key: 'quantityConfirmed', original: 'mengeGesichert', column: 'Menge_gesichert', role: 'counted', kind: 'text' },
  { key: 'dimensionsNote', original: 'bauformMasse', column: 'Bauform_Masse', role: 'dimensions', kind: 'text' },
  { key: 'electricalParameters', original: 'elektrischeParameter', column: 'Elektrische_Parameter', role: 'electrical', kind: 'text' },
  { key: 'manufacturer', original: 'hersteller', column: 'Hersteller', role: 'maker', kind: 'text' },
  { key: 'modelType', original: 'typModell', column: 'Typ_Modell', role: 'model', kind: 'text' },
  { key: 'manufacturerNumber', original: 'herstellerArtikelnr', column: 'Hersteller_Artikelnr', role: 'makerNumber', kind: 'text' },
  { key: 'ean', column: 'EAN_Barcode', role: 'barcode', kind: 'text' },
  { key: 'unit', original: 'einheit', column: 'Einheit', role: 'unit', kind: 'text' },
  { key: 'widthMM', original: 'breiteMM', column: 'Breite_mm', role: 'width', kind: 'real' },
  { key: 'heightMM', original: 'hoeheMM', column: 'Hoehe_mm', role: 'height', kind: 'real' },
  { key: 'depthMM', original: 'tiefeMM', column: 'Tiefe_mm', role: 'depth', kind: 'real' },
  { key: 'lengthMM', original: 'laengeMM', column: 'Laenge_mm', role: 'length', kind: 'real' },
  { key: 'voltageV', original: 'spannungV', column: 'Spannung_V', role: 'voltage', kind: 'real' },
  { key: 'currentA', original: 'stromA', column: 'Strom_A', role: 'current', kind: 'real' },
  { key: 'pitchMM', original: 'rastermassMM', column: 'Rastermass_mm', role: 'pitch', kind: 'real' },
  { key: 'tags', column: 'Tags', role: 'tags', kind: 'text' },
  { key: 'productLink', original: 'produktlink', column: 'Produktlink', role: 'link', kind: 'text' },
  { key: 'datasheetLink', original: 'datenblattLink', column: 'Datenblatt_Link', role: 'datasheet', kind: 'text' },
  { key: 'condition', original: 'zustand', column: 'Zustand', role: 'condition', kind: 'text' },
  { key: 'confidence', original: 'konfidenz', column: 'Konfidenz', role: 'confidence', kind: 'text' },
  { key: 'photoSource', original: 'quelleFoto', column: 'Quelle_Foto', role: 'photoSource', kind: 'text' },
  { key: 'sfSymbol', column: 'SF_Symbol', role: 'symbol', kind: 'text' },
  { key: 'referenceLink', original: 'referenzlink', column: 'Referenzlink', role: 'referenceLink', kind: 'text' },
  { key: 'imageFile', original: 'bilddatei', column: 'Bilddatei', kind: 'text' },
  { key: 'minQuantity', original: 'minMenge', column: 'Mindestbestand', role: 'minimum', kind: 'int' },
  { key: 'statusRaw', column: 'Status', kind: 'text' },
  { key: 'extraImages', original: 'weitereBilder', column: 'Weitere_Bilder', kind: 'text' },
  { key: 'targetQuantity', column: 'Sollbestand', kind: 'int' },
  { key: 'extraFieldsJSON', column: 'extraFieldsJSON', kind: 'text' },
  { key: 'originJSON', column: 'originJSON', kind: 'text' },
  { key: 'material', column: 'Material', role: 'material', kind: 'text' },
  { key: 'color', column: 'Farbe', role: 'color', kind: 'text' },
]
/** What the table shows when no pack names the columns: the Item properties a person reads. */
const HIDDEN = new Set(['position', 'statusRaw', 'extraImages', 'extraFieldsJSON', 'originJSON', 'imageFile', 'sfSymbol'])

type Field = { id: string; name: string; type: 'text' | 'number'; role?: string }
type Dataset = { id: string; name: string; mark: string; store: string; packs: string[]; images: string; folder: boolean }
type Row = Record<string, unknown>
/** A refusal the person reads: a key of Resources/stash.localizable.json and its values. */
export type Result = { error?: { key: string; args: string[] } }
class Refusal extends Error {
  constructor(readonly key: string, readonly args: string[] = []) { super(key) }
}
const refused = (work: () => void): Result => {
  try { work(); return {} } catch (error) {
    if (error instanceof Refusal) return { error: { key: error.key, args: error.args } }
    throw error
  }
}
/** ItemStatus.blocksStock, with the German forms an older store may still hold. */
const BLOCKING: Record<string, string> = { locked: 'locked', gesperrt: 'locked', archived: 'archived', archiviert: 'archived' }

const upper = (name: string) => 'Z' + name.toUpperCase()

function datasets(): Dataset[] {
  const file = path.join(root, 'datasets.json')
  const saved: Partial<Dataset & { folder: unknown }>[] = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : []
  const anchor = saved.find((d) => d.id === mainDataset.id)
  const all = [{ ...mainDataset, name: anchor?.name ?? mainDataset.name, mark: anchor?.mark ?? mainDataset.mark, packs: anchor?.packs ?? [] },
    ...saved.filter((d) => d.id !== mainDataset.id && d.store !== mainDataset.store)]
  return all.map((d) => ({
    id: d.id!, name: d.name!, mark: d.mark ?? '', store: d.store!, packs: d.packs ?? [], folder: !!d.folder,
    images: d.id === mainDataset.id ? 'Images' : `Images-${d.id}`,
  }))
}

function find(id: string) {
  const found = datasets().find((d) => d.id === id)
  if (!found) throw new Error('no dataset ' + id)
  return found
}

function open(dataset: Dataset, write = false) {
  const file = path.join(root, dataset.store)
  if (!fs.existsSync(file)) return undefined
  const db = new DatabaseSync(file, write ? {} : { readOnly: true })
  db.exec('PRAGMA busy_timeout = 5000')
  return db
}

function columns(db: DatabaseSync, table: string) {
  return new Set((db.prepare(`PRAGMA table_info(${table})`).all() as { name: string }[]).map((c) => c.name))
}

/** Property key to column name, and the properties that map to neither candidate. */
function resolve(db: DatabaseSync, table: string) {
  const have = columns(db, table)
  const mapped: Record<string, string> = {}
  const unmapped: string[] = []
  for (const prop of PROPS) {
    const column = [upper(prop.key), prop.original && upper(prop.original)].find((c) => c && have.has(c))
    if (column) mapped[prop.key] = column
    else unmapped.push(prop.key)
  }
  return { mapped, unmapped, have }
}

export function packs() {
  if (!fs.existsSync(packsRoot)) return []
  const found: { id: string; title: string; fields: { column: string; role: string }[] }[] = []
  for (const folder of fs.readdirSync(packsRoot).sort()) {
    try {
      const object = JSON.parse(fs.readFileSync(path.join(packsRoot, folder, 'pack.json'), 'utf8'))
      const fields = (Array.isArray(object.felder) ? object.felder : [])
        .filter((f: Row) => typeof f.spalte === 'string' && typeof f.rolle === 'string')
        .map((f: Row) => ({ column: f.spalte as string, role: f.rolle as string }))
      const id = typeof object.name === 'string' && object.name ? object.name : folder
      found.push({ id, title: typeof object.anzeige === 'string' && object.anzeige ? object.anzeige : id, fields })
    } catch { /* a folder without a readable pack.json is no pack */ }
  }
  return found
}

export function listDatasets() {
  return datasets().map((d) => ({ id: d.id, name: d.name, pack: d.packs[0] ?? '', packs: d.packs, folder: d.folder }))
}

const fieldOf = (prop: Prop, name = prop.column.replaceAll('_', ' ')): Field => ({
  id: prop.key, name, type: prop.kind === 'text' ? 'text' : 'number', role: prop.role,
})

/** The columns of a dataset: the pack's `felder` where it names them, otherwise the Item properties. */
function fieldsFor(dataset: Dataset, rows: Row[]): Field[] {
  const named = packs().find((p) => dataset.packs.includes(p.id) && p.fields.length)
  if (named) {
    const used = new Set<string>()
    const list: Field[] = []
    for (const entry of named.fields) {
      if (entry.role === 'skip' || entry.role === 'image') continue
      const prop = PROPS.find((p) => !used.has(p.key) && p.column.toLowerCase() === entry.column.toLowerCase())
        ?? PROPS.find((p) => !used.has(p.key) && p.role === entry.role)
      if (prop) {
        used.add(prop.key)
        list.push(fieldOf(prop, entry.column))
      } else list.push({ id: 'extra:' + entry.column, name: entry.column, type: 'text' })
    }
    return list
  }
  const filled = (prop: Prop) => rows.some((r) => r[prop.key] !== undefined)
  return PROPS.filter((p) => !HIDDEN.has(p.key) && (p.role === 'title' || p.role === 'quantity' || filled(p))).map((p) => fieldOf(p))
}

export function items(id: string) {
  const dataset = find(id)
  const empty = { fields: [] as Field[], items: [] as unknown[], unmapped: [] as string[] }
  const db = open(dataset)
  if (!db) return empty
  try {
    if (!columns(db, 'ZITEM').size) return empty
    const { mapped, unmapped } = resolve(db, 'ZITEM')
    const select = Object.entries(mapped).map(([key, column]) => `${column} as "${key}"`).join(', ')
    const rows = db.prepare(`select ${select} from ZITEM`).all() as Row[]
    const history = new Map<number, unknown[]>()
    if (columns(db, 'ZSTOCKENTRY').size) {
      const entry = entryColumns(db)
      for (const row of db.prepare(`select ${entry} from ZSTOCKENTRY order by ZDATE desc`).all() as Row[]) {
        const list = history.get(row.pos as number) ?? []
        list.push({ at: new Date(((row.date as number) + coreDataEpoch) * 1000).toISOString(), who: row.who, text: row.text, delta: row.delta, after: row.after, reason: row.reason })
        history.set(row.pos as number, list)
      }
    }
    const clean = rows.map((row) => {
      const out: Row = {}
      for (const [key, value] of Object.entries(row)) if (value !== null && value !== undefined && value !== '') out[key] = value
      return out
    })
    const fields = fieldsFor(dataset, clean)
    const images = path.join(root, dataset.images)
    return {
      fields,
      unmapped,
      items: clean.map((row, index) => {
        const values: Record<string, string | number> = {}
        let extra: Record<string, string> = {}
        try { extra = row.extraFieldsJSON ? JSON.parse(row.extraFieldsJSON as string) : {} } catch { /* extra values stay as stored */ }
        for (const field of fields) {
          const value = field.id.startsWith('extra:') ? extra[field.id.slice(6)] : row[field.id]
          if (value !== undefined) values[field.id] = value as string | number
        }
        let origin = ''
        try { origin = row.originJSON ? JSON.parse(row.originJSON as string).src ?? '' : '' } catch { /* unreadable origin stays empty */ }
        const position = (row.position as number | undefined) ?? index
        const file = row.imageFile ? path.join(images, String(row.imageFile)) : ''
        return {
          id: String(position),
          values,
          origin,
          status: row.statusRaw ?? '',
          imagePath: file && fs.existsSync(file) ? file : undefined,
          stock: history.get(position) ?? [],
        }
      }),
    }
  } finally {
    db.close()
  }
}

const STOCK = { pos: ['itemPosition', 'itemPos'], date: ['date'], who: ['who'], text: ['text'], delta: ['delta'], after: ['after'], reason: ['reasonRaw'], reverted: ['reverted'], isUndo: ['isUndo'] }
function stockColumns(db: DatabaseSync) {
  const have = columns(db, 'ZSTOCKENTRY')
  const found: Record<string, string> = {}
  for (const [key, names] of Object.entries(STOCK)) {
    const column = names.map(upper).find((c) => have.has(c))
    if (column) found[key] = column
  }
  return found
}
const entryColumns = (db: DatabaseSync) => Object.entries(stockColumns(db)).map(([key, column]) => `${column} as "${key}"`).join(', ')

/** Runs a write the way Core Data does: one immediate transaction, so the Swift app and this one never interleave. */
function transaction<T>(dataset: Dataset, work: (db: DatabaseSync) => T): T {
  const db = open(dataset, true)
  if (!db) throw new Error('no store for ' + dataset.id)
  try {
    db.exec('BEGIN IMMEDIATE')
    try {
      const result = work(db)
      db.exec('COMMIT')
      return result
    } catch (error) {
      db.exec('ROLLBACK')
      throw error
    }
  } finally {
    db.close()
  }
}

function itemColumn(db: DatabaseSync, key: string) {
  const column = resolve(db, 'ZITEM').mapped[key]
  if (!column) throw new Error('no column for ' + key)
  return column
}

/** Changes one field of an item and counts the row's version (Z_OPT) up. `key` is an Item property, or `extra:<column>`. */
export function setValue(datasetId: string, position: number, key: string, value: string | number | null): Result {
  return refused(() => transaction(find(datasetId), (db) => {
    const where = itemColumn(db, 'position')
    if (key.startsWith('extra:')) {
      const column = itemColumn(db, 'extraFieldsJSON')
      const row = db.prepare(`select ${column} as json from ZITEM where ${where} = ?`).get(position) as { json: string } | undefined
      let extra: Record<string, unknown> = {}
      try { extra = row?.json ? JSON.parse(row.json) : {} } catch { /* rewritten below */ }
      if (value === null || value === '') delete extra[key.slice(6)]
      else extra[key.slice(6)] = String(value)
      const json = Object.keys(extra).length ? JSON.stringify(extra, Object.keys(extra).sort()) : ''
      db.prepare(`update ZITEM set ${column} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(json, position)
      return
    }
    const prop = PROPS.find((p) => p.key === key)
    if (!prop || key === 'position') throw new Error('not writable: ' + key)
    if (key === 'quantity') throw new Error('quantity goes through setQuantity')
    const stored = prop.kind === 'text' ? String(value ?? '') : value === null || value === '' ? (prop.kind === 'int' ? 0 : null) : Number(value)
    db.prepare(`update ZITEM set ${itemColumn(db, key)} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(stored as string | number | null, position)
  }))
}

type Stocked = { where: string; quantity: string; quantityNow: number; unit: string }

/** The item's current quantity, refusing stock changes on locked and archived items as StockEngine.check does. */
function stocked(db: DatabaseSync, position: number): Stocked {
  const mapped = resolve(db, 'ZITEM').mapped
  const where = itemColumn(db, 'position')
  const quantity = itemColumn(db, 'quantity')
  const extra = ['statusRaw', 'unit'].filter((k) => mapped[k]).map((k) => `${mapped[k]} as ${k}`).join(', ')
  const row = db.prepare(`select ${quantity} as quantity${extra ? ', ' + extra : ''} from ZITEM where ${where} = ?`).get(position) as
    { quantity: number; statusRaw?: string; unit?: string } | undefined
  if (!row) throw new Error('no item ' + position)
  const blocked = BLOCKING[row.statusRaw ?? '']
  if (blocked) throw new Refusal('stash.error.stockLocked.' + blocked, [String(position)])
  return { where, quantity, quantityNow: row.quantity, unit: row.unit ?? '' }
}

/** Moves an item to `target` and adds the StockEntry in the same transaction, the way StockEngine.apply does. */
function apply(db: DatabaseSync, position: number, now: Stocked, target: number, entry: { who: string; text: string; reason: string; isUndo: boolean }) {
  const delta = target - now.quantityNow
  if (target < 0) throw new Refusal('stash.error.belowZero', [String(position), `${now.quantityNow} ${now.unit}`.trim()])
  db.prepare(`update ZITEM set ${now.quantity} = ?, Z_OPT = Z_OPT + 1 where ${now.where} = ?`).run(target, position)
  const columns = stockColumns(db)
  const key = db.prepare("select Z_ENT as ent, Z_MAX as max from Z_PRIMARYKEY where Z_NAME = 'StockEntry'").get() as { ent: number; max: number } | undefined
  if (!key) throw new Error('no StockEntry entity in the store')
  const values: Record<string, string | number> = {
    pos: position, date: Date.now() / 1000 - coreDataEpoch, who: entry.who, text: entry.text, delta, after: target,
    reason: entry.reason, reverted: 0, isUndo: entry.isUndo ? 1 : 0,
  }
  const names = ['Z_PK', 'Z_ENT', 'Z_OPT', ...Object.values(columns)]
  const params = [key.max + 1, key.ent, 1, ...Object.keys(columns).map((k) => values[k])]
  db.prepare(`insert into ZSTOCKENTRY (${names.join(', ')}) values (${names.map(() => '?').join(', ')})`).run(...params)
  db.prepare("update Z_PRIMARYKEY set Z_MAX = ? where Z_NAME = 'StockEntry'").run(key.max + 1)
}

/** StockEngine.set: the target is a count, the default reason a correction. */
export function setQuantity(datasetId: string, position: number, target: number, who: string, text: string, reason: string): Result {
  return refused(() => transaction(find(datasetId), (db) => {
    if (!Number.isInteger(target) || target < 0) throw new Refusal('stash.error.negativeTarget')
    const now = stocked(db, position)
    if (target === now.quantityNow) return
    apply(db, position, now, target, { who, text, reason: reason || 'correction', isUndo: false })
  }))
}

/** StockEngine.undoLast: books the last entry back as a correction marked as undo, and marks that entry reverted. `undoOf` holds {1} for its text. */
export function undoStock(datasetId: string, position: number, who: string, undo: string, undoOf: string): Result {
  return refused(() => transaction(find(datasetId), (db) => {
    const columns = stockColumns(db)
    const last = db.prepare(
      `select Z_PK as pk, ${columns.delta} as delta, ${columns.text} as text from ZSTOCKENTRY where ${columns.pos} = ? and ${columns.reverted} = 0 and ${columns.isUndo} = 0 order by ${columns.date} desc limit 1`,
    ).get(position) as { pk: number; delta: number; text: string } | undefined
    if (!last) throw new Refusal('stash.error.nothingToUndo')
    const now = stocked(db, position)
    apply(db, position, now, now.quantityNow - last.delta, { who, text: last.text ? undoOf.replace('{1}', last.text) : undo, reason: 'correction', isUndo: true })
    db.prepare(`update ZSTOCKENTRY set ${columns.reverted} = 1, Z_OPT = Z_OPT + 1 where Z_PK = ?`).run(last.pk)
  }))
}
