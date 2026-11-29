// Reads and writes the Stash the Swift app keeps: DIYStash/datasets.json, one SwiftData (Core Data SQLite) store per dataset
// and the packs in alfa_os/packs. Column names are not known in advance: every property is looked up in PRAGMA table_info,
// first as Z + PROPERTY, then as Z + ORIGINALNAME, and what maps to neither is reported, never an error.
import fs from 'node:fs'
import path from 'node:path'
import { createHash, randomUUID } from 'node:crypto'
import { DatabaseSync } from 'node:sqlite'
import { app } from 'electron'
import diyPack from '../../../Resources/stash_diy_pack.json'
import groupIcons from '../../../Resources/stash_groups.json'
import { readNumber, tidy } from '../shared/basics'
import type { Result } from '../shared/basics'
import type { PackFilter, StashPack, ValueOrigin } from '../shared/stash_record'
import { message } from './settings'
import { columns, open as openFile, stashSupport, support, text as storedText, transaction as inTransaction } from './sqlite'

const root = stashSupport
const packsRoot = path.join(support, 'packs')
/** The first area is the one in DIYStash.store; what is DIY about it is the DIY pack's, so its name is the neutral one. */
const mainDataset = { id: 'main', get name() { return message('stash.area.first') }, get mark() { return markOf(message('stash.area.first')) }, store: 'DIYStash.store', packs: [] as string[] }
/** Core Data counts seconds from 2001-01-01. */
const coreDataEpoch = 978307200

/** text; count (a number every item has, decimals allowed, 0 when empty); real (a number an item may leave empty). */
type Kind = 'text' | 'count' | 'real'
/** One Item property: the Swift name, its German originalName, the export column and the pack role (SourceRole). `special`: a column only a pack names or the entries hold shows. */
type Prop = { key: string; original?: string; column: string; role?: string; kind: Kind; special?: true }
const PROPS: Prop[] = [
  { key: 'position', original: 'pos', column: 'Pos', kind: 'count' },
  { key: 'container', column: 'Container', role: 'place', kind: 'text' },
  { key: 'mainCategory', original: 'hauptkategorie', column: 'Hauptkategorie', role: 'group', kind: 'text' },
  { key: 'subcategory', original: 'unterkategorie', column: 'Unterkategorie', role: 'subgroup', kind: 'text' },
  { key: 'name', original: 'bezeichnung', column: 'Artikelbezeichnung', role: 'title', kind: 'text' },
  { key: 'quantity', original: 'menge', column: 'Menge', role: 'quantity', kind: 'count' },
  { key: 'quantityConfirmed', original: 'mengeGesichert', column: 'Menge_gesichert', role: 'counted', kind: 'text' },
  { key: 'dimensionsNote', original: 'bauformMasse', column: 'Bauform_Masse', role: 'dimensions', kind: 'text' },
  { key: 'electricalParameters', original: 'elektrischeParameter', column: 'Elektrische_Parameter', role: 'electrical', kind: 'text', special: true },
  { key: 'manufacturer', original: 'hersteller', column: 'Hersteller', role: 'maker', kind: 'text' },
  { key: 'modelType', original: 'typModell', column: 'Typ_Modell', role: 'model', kind: 'text' },
  { key: 'manufacturerNumber', original: 'herstellerArtikelnr', column: 'Hersteller_Artikelnr', role: 'makerNumber', kind: 'text' },
  { key: 'ean', column: 'EAN_Barcode', role: 'barcode', kind: 'text' },
  { key: 'unit', original: 'einheit', column: 'Einheit', role: 'unit', kind: 'text' },
  { key: 'widthMM', original: 'breiteMM', column: 'Breite_mm', role: 'width', kind: 'real' },
  { key: 'heightMM', original: 'hoeheMM', column: 'Hoehe_mm', role: 'height', kind: 'real' },
  { key: 'depthMM', original: 'tiefeMM', column: 'Tiefe_mm', role: 'depth', kind: 'real' },
  { key: 'lengthMM', original: 'laengeMM', column: 'Laenge_mm', role: 'length', kind: 'real' },
  { key: 'voltageV', original: 'spannungV', column: 'Spannung_V', role: 'voltage', kind: 'real', special: true },
  { key: 'currentA', original: 'stromA', column: 'Strom_A', role: 'current', kind: 'real', special: true },
  { key: 'pitchMM', original: 'rastermassMM', column: 'Rastermass_mm', role: 'pitch', kind: 'real', special: true },
  { key: 'tags', column: 'Tags', role: 'tags', kind: 'text' },
  { key: 'productLink', original: 'produktlink', column: 'Produktlink', role: 'link', kind: 'text' },
  { key: 'datasheetLink', original: 'datenblattLink', column: 'Datenblatt_Link', role: 'datasheet', kind: 'text' },
  { key: 'condition', original: 'zustand', column: 'Zustand', role: 'condition', kind: 'text' },
  { key: 'confidence', original: 'konfidenz', column: 'Konfidenz', role: 'confidence', kind: 'text' },
  { key: 'photoSource', original: 'quelleFoto', column: 'Quelle_Foto', role: 'photoSource', kind: 'text' },
  { key: 'sfSymbol', column: 'SF_Symbol', role: 'symbol', kind: 'text' },
  { key: 'referenceLink', original: 'referenzlink', column: 'Referenzlink', role: 'referenceLink', kind: 'text' },
  { key: 'imageFile', original: 'bilddatei', column: 'Bilddatei', kind: 'text' },
  { key: 'minQuantity', original: 'minMenge', column: 'Mindestbestand', role: 'minimum', kind: 'count' },
  { key: 'statusRaw', column: 'Status', kind: 'text' },
  { key: 'extraImages', original: 'weitereBilder', column: 'Weitere_Bilder', kind: 'text' },
  { key: 'targetQuantity', column: 'Sollbestand', kind: 'count' },
  { key: 'extraFieldsJSON', column: 'extraFieldsJSON', kind: 'text' },
  { key: 'originJSON', column: 'originJSON', kind: 'text' },
  { key: 'material', column: 'Material', role: 'material', kind: 'text' },
  { key: 'color', column: 'Farbe', role: 'color', kind: 'text' },
  { key: 'customRank', column: 'customRank', kind: 'count' },
  { key: 'sourceKey', column: 'sourceKey', kind: 'text' },
]
/** What is no column: the position (the item's number), the status and the photo files (their own controls) and the bookkeeping of the sync. Every other property is a column. */
const HIDDEN = new Set(['position', 'statusRaw', 'extraImages', 'extraFieldsJSON', 'originJSON', 'imageFile', 'customRank', 'sourceKey'])

/** A column. `fixed` is an Item property: the model gives its name and role, so a person cannot rename or remove it. */
type FieldType = 'text' | 'number' | 'price' | 'link'
type Field = { id: string; name: string; type: FieldType; role?: string; fixed?: boolean }
/** An extra column of an area: its name and what it holds. Stored with the area's entry in datasets.json, so an area without items keeps it. */
type Column = { name: string; type: FieldType }
type Dataset = { id: string; name: string; mark: string; store: string; packs: string[]; images: string; attachments: string; folder: boolean; columns: Column[] }
type Row = Record<string, unknown>
class Refusal extends Error {
  constructor(readonly key: string, readonly args: string[] = []) { super(key) }
}
const refused = <T extends object = object>(work: () => T | void): Result & Partial<T> => {
  try { return (work() ?? {}) as Result & Partial<T> } catch (error) {
    if (error instanceof Refusal) return { error: { key: error.key, args: error.args } } as Result & Partial<T>
    throw error
  }
}
/** ItemStatus(stored:), with the German forms an older store may still hold; an unreadable value counts as active, as Item.status does. */
const STATUS: Record<string, string> = { draft: 'draft', entwurf: 'draft', active: 'active', aktiv: 'active', locked: 'locked', gesperrt: 'locked', archived: 'archived', archiviert: 'archived' }
const statusOf = (raw: unknown) => STATUS[String(raw ?? '')] ?? 'active'

const upper = (name: string) => 'Z' + name.toUpperCase()

const datasetsFile = () => path.join(root, 'datasets.json')
const readSaved = (): Row[] => (fs.existsSync(datasetsFile()) ? JSON.parse(fs.readFileSync(datasetsFile(), 'utf8')) : [])
function writeSaved(saved: Row[]) {
  fs.mkdirSync(root, { recursive: true })
  const temporary = datasetsFile() + '.tmp'
  fs.writeFileSync(temporary, JSON.stringify(saved, null, 2))
  fs.renameSync(temporary, datasetsFile())
}

/** The time an aside file is named for: ISO 8601 to the millisecond, with ":" as "-". */
const stamp = () => new Date().toISOString().replaceAll(':', '-')

/**
 * Makes the file or folder `<before><stamp><after>` that nothing else has: a name that is taken gets "_2", "_3" ... after the stamp.
 * `make` creates it and must fail when it exists (flag 'wx', or a folder without `recursive`), so two writes in one millisecond never share a name.
 */
function claimAside<T>(folder: string, before: string, after: string, make: (target: string) => T): { name: string; made: T } {
  fs.mkdirSync(folder, { recursive: true })
  const time = stamp()
  for (let number = 1; ; number++) {
    const name = before + time + (number > 1 ? '_' + number : '') + after
    try { return { name, made: make(path.join(folder, name)) } } catch (error) {
      if ((error as NodeJS.ErrnoException).code !== 'EEXIST') throw error
    }
  }
}

const FIELD_TYPES: FieldType[] = ['text', 'number', 'price', 'link']
const typeOf = (value: unknown): FieldType => FIELD_TYPES.find((type) => type === value) ?? 'text'
/** The extra columns an entry of datasets.json holds: what has a name, each name once. */
const columnsOf = (value: unknown): Column[] => {
  const seen = new Set<string>()
  return (Array.isArray(value) ? value : []).flatMap((entry: Row) => {
    const name = typeof entry?.name === 'string' ? entry.name : ''
    if (!name || seen.has(name)) return []
    seen.add(name)
    return [{ name, type: typeOf(entry.type) }]
  })
}

function datasets(): Dataset[] {
  const file = datasetsFile()
  const saved = readSaved() as (Partial<Dataset> & { columns?: unknown })[]
  const anchor = saved.find((d) => d.id === mainDataset.id)
  const first = { ...mainDataset, name: anchor?.name ?? mainDataset.name, mark: anchor?.mark ?? mainDataset.mark, packs: anchor?.packs ?? [], columns: anchor?.columns }
  // The first area is the default only while there is no list; once the list is written it has the first area when the first area is in it, so it can be removed like any other.
  const all: (Partial<Dataset> & { columns?: unknown })[] = [...(anchor || !fs.existsSync(file) ? [first] : []), ...saved.filter((d) => d.id !== mainDataset.id && d.store !== mainDataset.store)]
  return all.map((d) => ({
    id: d.id!, name: d.name!, mark: d.mark ?? '', store: d.store!, packs: d.packs ?? [], folder: !!d.folder, columns: columnsOf(d.columns),
    images: d.id === mainDataset.id ? 'Images' : `Images-${d.id}`,
    attachments: d.id === mainDataset.id ? 'Attachments' : `Attachments-${d.id}`,
  }))
}

function find(id: string) {
  const found = datasets().find((d) => d.id === id)
  if (!found) throw new Error('no dataset ' + id)
  return found
}

const open = (dataset: Dataset) => openFile(path.join(root, dataset.store))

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

const english = () => app.getLocale().slice(0, 2) === 'en'
const words = (value: unknown) => (Array.isArray(value) ? value.filter((w): w is string => typeof w === 'string') : undefined)

/** The filters of a pack.json: `filter` entries with a role; the title in the app's language (`en` for English). */
function filtersOf(list: unknown): PackFilter[] {
  return (Array.isArray(list) ? list : []).flatMap((f: Row) => {
    if (typeof f?.id !== 'string' || typeof f.rolle !== 'string') return []
    const title = (english() && typeof f.en === 'string' ? f.en : typeof f.titel === 'string' ? f.titel : '') || f.id
    return [{ id: f.id, title, icon: typeof f.symbol === 'string' ? f.symbol : 'filter', role: f.rolle, values: words(f.werte)?.map((w) => w.toLowerCase()), begins: words(f.beginnt) }]
  })
}

/** What ships with the app: the DIY pack, with the icons Resources/stash_groups.json gives its groups. A pack of the same name in alfa_os/packs replaces it. */
const shipped = (): StashPack => ({
  id: diyPack.name,
  title: english() ? diyPack.en : diyPack.anzeige,
  fields: diyPack.felder.map((f) => ({ column: f.spalte, role: f.rolle })),
  filters: filtersOf(diyPack.filter),
  symbols: groupIcons.icons as Record<string, string>,
})

export function packs(): StashPack[] {
  const found: StashPack[] = []
  if (fs.existsSync(packsRoot)) {
    for (const folder of fs.readdirSync(packsRoot).sort()) {
      try {
        const object = JSON.parse(fs.readFileSync(path.join(packsRoot, folder, 'pack.json'), 'utf8'))
        const fields = (Array.isArray(object.felder) ? object.felder : [])
          .filter((f: Row) => typeof f.spalte === 'string' && typeof f.rolle === 'string')
          .map((f: Row) => ({ column: f.spalte as string, role: f.rolle as string }))
        const id = typeof object.name === 'string' && object.name ? object.name : folder
        const symbols = object.symbole && typeof object.symbole === 'object' ? Object.fromEntries(Object.entries(object.symbole).filter(([, icon]) => typeof icon === 'string')) as Record<string, string> : {}
        found.push({ id, title: typeof object.anzeige === 'string' && object.anzeige ? object.anzeige : id, fields, filters: filtersOf(object.filter), symbols })
      } catch { /* a folder without a readable pack.json is no pack */ }
    }
  }
  const own = shipped()
  return found.some((p) => p.id.toLowerCase() === own.id) ? found : [own, ...found]
}

export function listDatasets() {
  return datasets().map((d) => ({ id: d.id, name: d.name, pack: d.packs[0] ?? '', packs: d.packs, folder: d.folder }))
}

/** Dataset.mark(of:) for a name: the first letters of its first and last word (Initials.from without its special cases). */
function markOf(name: string) {
  const words = name.split(/\s+/).filter((w) => /\p{L}/u.test(w))
  const face = (word: string) => (word.match(/\p{L}/u)?.[0] ?? '').toUpperCase()
  if (!words.length) return '?'
  return words.length > 1 ? face(words[0]) + face(words[words.length - 1]) : face(words[0])
}

/** An entry of datasets.json, changed and written back; every other entry and field stays as it is. The first area has no entry while there is no list: it gets one here. */
function updateEntry(id: string, change: (entry: Row) => void) {
  const saved = readSaved()
  let entry = saved.find((d) => d.id === id)
  if (!entry) {
    if (id !== mainDataset.id) throw new Refusal('stash.app.writeFailed', ['no dataset ' + id])
    entry = { id, name: mainDataset.name, mark: mainDataset.mark, store: mainDataset.store, packs: [] }
    saved.unshift(entry)
  }
  change(entry)
  writeSaved(saved)
}

/** The pack an area starts from, changed in datasets.json (none: an empty list). */
export function setPack(id: string, pack: string): Result {
  return refused(() => updateEntry(id, (entry) => { entry.packs = pack ? [pack] : [] }))
}

/** DatasetShelf.rename: the new name and its mark in datasets.json. */
export function renameDataset(id: string, name: string): Result {
  return refused(() => {
    const trimmed = name.trim()
    if (!trimmed) return
    updateEntry(id, (entry) => Object.assign(entry, { name: trimmed, mark: markOf(trimmed) }))
  })
}

const LINK_ROLES = new Set(['link', 'datasheet', 'referenceLink'])
const fieldOf = (prop: Prop, name = prop.column.replaceAll('_', ' ')): Field => ({
  id: prop.key, name, type: prop.kind !== 'text' ? 'number' : LINK_ROLES.has(prop.role ?? '') ? 'link' : 'text', role: prop.role, fixed: true,
})

/** An extra field's text as its column holds it: a number or price column reads as a number when the text is one. */
const typedExtra = (field: Field, raw: string | undefined): string | number | undefined =>
  raw !== undefined && raw !== '' && (field.type === 'number' || field.type === 'price') ? (decimal(raw) ?? raw) : raw

/** Reads an item's extra fields. A text that is no JSON object is kept whole as the extra field "Zusatzfelder (unlesbar)", so that nothing of it is lost or refused. */
function extrasOf(json: unknown): Record<string, string> {
  const raw = storedText(json)
  if (!raw) return {}
  try {
    const object = JSON.parse(raw)
    if (object && typeof object === 'object' && !Array.isArray(object))
      return Object.fromEntries(Object.entries(object).map(([key, value]) => [key, typeof value === 'string' ? value : String(value)]))
  } catch { /* kept as a field below */ }
  return { [message('stash.extra.unreadable')]: raw }
}

/** The extra fields as the column holds them: sorted keys, empty when there are none. */
const extrasJSON = (extra: Record<string, unknown>) => (Object.keys(extra).length ? JSON.stringify(extra, Object.keys(extra).sort()) : '')

/** A column name as a pack may write it: "Menge_gesichert" and "Menge gesichert" are one column. */
const spoken = (name: string) => name.toLowerCase().replaceAll('_', ' ')

/**
 * The columns of a dataset: every Item property and every extra field. The pack's `felder` decide the order and the names, never whether a column shows;
 * what the pack does not name follows in the order of the properties, then the extra columns the area defines, then the extra fields some item holds.
 */
function fieldsFor(dataset: Dataset, rows: Row[]): Field[] {
  const named = packs().find((p) => dataset.packs.includes(p.id) && p.fields.length)
  const used = new Set<string>()
  const list: Field[] = []
  const seen = new Set<string>()
  const defined = new Map(dataset.columns.map((c) => [c.name, c.type]))
  const extra = (name: string) => {
    if (seen.has(name)) return
    seen.add(name)
    list.push({ id: 'extra:' + name, name, type: defined.get(name) ?? 'text' })
  }
  for (const entry of named?.fields ?? []) {
    if (entry.role === 'image') continue
    const prop = PROPS.find((p) => !used.has(p.key) && spoken(p.column) === spoken(entry.column))
      ?? PROPS.find((p) => !used.has(p.key) && p.role && p.role === entry.role)
    if (prop) {
      used.add(prop.key)
      if (!HIDDEN.has(prop.key)) list.push(fieldOf(prop, entry.column))
    } else extra(entry.column)
  }
  // A special column that no pack names shows once an entry holds a value in it.
  for (const prop of PROPS) if (!used.has(prop.key) && !HIDDEN.has(prop.key) && (!prop.special || rows.some((row) => row[prop.key] !== undefined))) list.push(fieldOf(prop))
  for (const column of dataset.columns) extra(column.name)
  for (const row of rows) for (const key of Object.keys(extrasOf(row.extraFieldsJSON))) extra(key)
  return list
}

/** What no entry of an area holds as a value: a count of 0 that is no stock (a minimum or a target of 0 is none). */
const NONE_IS_EMPTY = new Set(PROPS.filter((p) => p.kind === 'count' && p.role !== 'quantity' && !HIDDEN.has(p.key)).map((p) => p.key))

/** ItemOrigin: where an entry came from (`src`), and for every imported column its text and the time it was first read like that. An origin that is no JSON object has nothing. */
type Origin = { src: string; at: string; values: Record<string, string>; since: Record<string, string> }
function readOrigin(raw: unknown): Origin {
  const none: Origin = { src: '', at: '', values: {}, since: {} }
  if (typeof raw !== 'string' || !raw) return none
  try {
    const object = JSON.parse(raw)
    if (!object || typeof object !== 'object' || Array.isArray(object)) return none
    const strings = (value: unknown): Record<string, string> =>
      value && typeof value === 'object' && !Array.isArray(value) ? Object.fromEntries(Object.entries(value).filter(([, text]) => typeof text === 'string')) as Record<string, string> : {}
    return { src: typeof object.src === 'string' ? object.src : '', at: typeof object.at === 'string' ? object.at : '', values: strings(object.values), since: strings(object.since) }
  } catch { return none }
}

/** Whether a value is still the text it was imported as; a number is compared as a number. */
function sameValue(now: string | number | undefined, first: string) {
  if (now === undefined) return first === ''
  if (typeof now === 'number') return Number(first.replace(',', '.')) === now
  return now === first
}

/**
 * An entry is counted when its stock says so: a quantity other than 0, a note in the counted column, a stock entry, or a quantity column its source gave.
 * Anything else is a 0 that nobody typed, and the entry is "not counted", never "0".
 */
const isCounted = (row: Row, entries: number, origin: Origin, quantityName: string) =>
  row.quantity !== 0 || !!row.quantityConfirmed || entries > 0 || quantityName in origin.values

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
        list.push({ at: day(row.date as number), who: row.who, text: row.text, delta: row.delta, after: row.after, reason: row.reason })
        history.set(row.pos as number, list)
      }
    }
    const clean = rows.map((row) => {
      const out: Row = {}
      for (const [key, value] of Object.entries(row)) if (value !== null && value !== undefined && value !== '' && !(value === 0 && NONE_IS_EMPTY.has(key))) out[key] = value
      return out
    })
    const fields = fieldsFor(dataset, clean)
    const images = path.join(root, dataset.images)
    return {
      fields,
      unmapped,
      bin: binOf(dataset, fields),
      items: clean.map((row, index) => {
        const values: Record<string, string | number> = {}
        const extra = extrasOf(row.extraFieldsJSON)
        const position = (row.position as number | undefined) ?? index
        const origin = readOrigin(row.originJSON)
        for (const field of fields) {
          if (field.id === 'quantity' && !isCounted(row, history.get(position)?.length ?? 0, origin, field.name)) continue
          const value = field.id.startsWith('extra:') ? typedExtra(field, extra[field.id.slice(6)]) : row[field.id]
          if (value !== undefined) values[field.id] = value as string | number
        }
        const origins: Record<string, ValueOrigin> = {}
        for (const field of fields) {
          const first = origin.values[field.name]
          if (first === undefined) continue
          origins[field.id] = { source: origin.src, since: origin.since[field.name], changed: !sameValue(values[field.id], first) }
        }
        const file = row.imageFile ? path.join(images, String(row.imageFile)) : ''
        return {
          id: String(position),
          values,
          origin: origin.src,
          origins,
          status: statusOf(row.statusRaw),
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
const transaction = <T>(dataset: Dataset, work: (db: DatabaseSync) => T): T => inTransaction(path.join(root, dataset.store), work)

function itemColumn(db: DatabaseSync, key: string) {
  const column = resolve(db, 'ZITEM').mapped[key]
  if (!column) throw new Error('no column for ' + key)
  return column
}

/** A number the person typed, as NumberText.parse reads it (a comma is a decimal point), decimals included. An empty value is 0 for a count and none for a measure; text that is no number is undefined. */
function numberOf(kind: 'count' | 'real', value: string | number | null): number | null | undefined {
  if (value === null || (typeof value === 'string' && !value.trim())) return kind === 'count' ? 0 : null
  const number = typeof value === 'number' ? value : readNumber(value, { kind: 'comma', strict: true })
  return number !== undefined && Number.isFinite(number) ? number : undefined
}

/** Changes one field of an item and counts the row's version (Z_OPT) up. `key` is an Item property, or `extra:<column>`. */
/** Text typed into a number field is no number: the number stays, and the text is kept in the extra field "<label> (Originaltext)", which the result names. */
export type Kept = { text: string; field: string }

/** Sets one extra field of an item (null takes it away from this item; an empty text keeps the field with no value). An unreadable text is an extra field of its own and stays. */
function setExtra(db: DatabaseSync, position: number, name: string, value: string | null) {
  const where = itemColumn(db, 'position')
  const column = itemColumn(db, 'extraFieldsJSON')
  const row = db.prepare(`select ${column} as json from ZITEM where ${where} = ?`).get(position) as { json: string } | undefined
  const extra: Record<string, unknown> = extrasOf(row?.json)
  if (value === null) delete extra[name]
  else extra[name] = value
  db.prepare(`update ZITEM set ${column} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(extrasJSON(extra), position)
}

/** Changes one field of an item and counts the row's version (Z_OPT) up. `key` is an Item property, or `extra:<column>`; `label` is the name the field has on screen. */
export function setValue(datasetId: string, position: number, key: string, value: string | number | null, label?: string): Result & { kept?: Kept } {
  return refused(() => transaction(find(datasetId), (db) => {
    const where = itemColumn(db, 'position')
    if (key.startsWith('extra:')) return void setExtra(db, position, key.slice(6), value === null ? null : String(value))
    if (key === 'statusRaw') {
      const status = STATUS[String(value ?? '')]
      if (!status) throw new Refusal('stash.error.statusUnknown', [String(value ?? '')])
      value = status
    }
    const prop = PROPS.find((p) => p.key === key)
    if (!prop || key === 'position') throw new Error('not writable: ' + key)
    const stored = prop.kind === 'text' ? String(value ?? '') : numberOf(prop.kind, value)
    if (stored === undefined) {
      const field = message('stash.import.original', label || prop.column.replaceAll('_', ' '))
      setExtra(db, position, field, String(value))
      return { kept: { text: String(value), field } }
    }
    if (key === 'quantity') throw new Error('quantity goes through setQuantity')
    db.prepare(`update ZITEM set ${itemColumn(db, key)} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(stored as string | number | null, position)
  }))
}

type Stocked = { where: string; quantity: string; quantityNow: number; unit: string }

/** The item's current quantity. The status is a marking only: stock books on locked and archived items too. */
function stocked(db: DatabaseSync, position: number): Stocked {
  const mapped = resolve(db, 'ZITEM').mapped
  const where = itemColumn(db, 'position')
  const quantity = itemColumn(db, 'quantity')
  const extra = ['unit'].filter((k) => mapped[k]).map((k) => `${mapped[k]} as ${k}`).join(', ')
  const row = db.prepare(`select ${quantity} as quantity${extra ? ', ' + extra : ''} from ZITEM where ${where} = ?`).get(position) as
    { quantity: number; unit?: string } | undefined
  if (!row) throw new Error('no item ' + position)
  return { where, quantity, quantityNow: row.quantity ?? 0, unit: row.unit ?? '' }
}

/** The next primary key of an entity, the way Core Data counts: Z_PRIMARYKEY holds the entity number and the highest key given out. */
function claimKey(db: DatabaseSync, entity: string) {
  const key = db.prepare('select Z_ENT as ent, Z_MAX as max from Z_PRIMARYKEY where Z_NAME = ?').get(entity) as { ent: number; max: number } | undefined
  if (!key) throw new Error(`no ${entity} entity in the store`)
  db.prepare('update Z_PRIMARYKEY set Z_MAX = ? where Z_NAME = ?').run(key.max + 1, entity)
  return { pk: key.max + 1, ent: key.ent }
}

/** Inserts one row with the bookkeeping columns Core Data keeps: Z_PK, Z_ENT and Z_OPT 1. */
function insert(db: DatabaseSync, table: string, key: { pk: number; ent: number }, values: Record<string, string | number | Uint8Array | null>) {
  const names = ['Z_PK', 'Z_ENT', 'Z_OPT', ...Object.keys(values)]
  db.prepare(`insert into ${table} (${names.join(', ')}) values (${names.map(() => '?').join(', ')})`).run(key.pk, key.ent, 1, ...Object.values(values))
}

/** Moves an item to `target` and adds the StockEntry in the same transaction, the way StockEngine.apply does. */
function apply(db: DatabaseSync, position: number, now: Stocked, target: number, entry: { who: string; text: string; reason: string; isUndo: boolean }) {
  const delta = tidy(target - now.quantityNow)
  db.prepare(`update ZITEM set ${now.quantity} = ?, Z_OPT = Z_OPT + 1 where ${now.where} = ?`).run(target, position)
  const columns = stockColumns(db)
  const key = claimKey(db, 'StockEntry')
  const values: Record<string, string | number> = {
    pos: position, date: Date.now() / 1000 - coreDataEpoch, who: entry.who, text: entry.text, delta, after: target,
    reason: entry.reason, reverted: 0, isUndo: entry.isUndo ? 1 : 0,
  }
  insert(db, 'ZSTOCKENTRY', key, Object.fromEntries(Object.entries(columns).map(([k, column]) => [column, values[k]])))
}

/** StockEngine.set: the target is a count, the default reason a correction. */
export function setQuantity(datasetId: string, position: number, target: number, who: string, text: string, reason: string): Result {
  return refused(() => transaction(find(datasetId), (db) => {
    if (!Number.isFinite(target)) throw new Refusal('stash.error.fieldNumber', ['quantity'])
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
    apply(db, position, now, tidy(now.quantityNow - last.delta), { who, text: last.text ? undoOf.replace('{1}', last.text) : undo, reason: 'correction', isUndo: true })
    db.prepare(`update ZSTOCKENTRY set ${columns.reverted} = 1, Z_OPT = Z_OPT + 1 where Z_PK = ?`).run(last.pk)
  }))
}

// Adding, deleting and restoring an item, the way ItemStore does it in the Swift app.

type Preset = { group?: string; subgroup?: string; place?: string }
type Cell = 'text' | 'int' | 'bool' | 'date' | 'optdate' | 'uuid'
/** One property of a related model: the Swift name and originalName for the column, and the key of the aside row (DatasetFileEngine.tables). */
type Piece = { key: string; names: string[]; cell: Cell; out: string; fallback?: string }
/** A model that touches an item's position: its table in the aside JSON (DatasetTable), its entity, and the aside keys that hold a position (positionColumns). */
type Related = { table: string; entity: string; pieces: Piece[]; positions: string[] }
const RELATED: Related[] = [
  { table: 'relations', entity: 'Relation', positions: ['pos_a', 'pos_b'], pieces: [
    { key: 'positionA', names: ['positionA', 'posA'], cell: 'int', out: 'pos_a' }, { key: 'kindRaw', names: ['kindRaw', 'typRaw'], cell: 'text', out: 'kind' },
    { key: 'positionB', names: ['positionB', 'posB'], cell: 'int', out: 'pos_b' }, { key: 'note', names: ['note', 'anmerkung'], cell: 'text', out: 'note' }] },
  { table: 'stock', entity: 'StockEntry', positions: ['pos'], pieces: [
    { key: 'itemPosition', names: ['itemPosition', 'itemPos'], cell: 'int', out: 'pos' }, { key: 'date', names: ['date'], cell: 'date', out: 'date' },
    { key: 'who', names: ['who'], cell: 'text', out: 'who' }, { key: 'reasonRaw', names: ['reasonRaw'], cell: 'text', out: 'reason' },
    { key: 'text', names: ['text'], cell: 'text', out: 'text' }, { key: 'delta', names: ['delta'], cell: 'int', out: 'delta' },
    { key: 'after', names: ['after'], cell: 'int', out: 'after' }, { key: 'reverted', names: ['reverted'], cell: 'bool', out: 'reverted' },
    { key: 'isUndo', names: ['isUndo'], cell: 'bool', out: 'undo' }] },
  { table: 'attachments', entity: 'Attachment', positions: ['pos'], pieces: [
    { key: 'itemPosition', names: ['itemPosition', 'itemPos'], cell: 'int', out: 'pos' }, { key: 'filename', names: ['filename'], cell: 'text', out: 'file' },
    { key: 'title', names: ['title'], cell: 'text', out: 'title' }, { key: 'added', names: ['added'], cell: 'date', out: 'added' }] },
  { table: 'parts', entity: 'BomLine', positions: ['parent', 'child'], pieces: [
    { key: 'parentPosition', names: ['parentPosition', 'parentPos'], cell: 'int', out: 'parent' },
    { key: 'childPosition', names: ['childPosition', 'childPos'], cell: 'int', out: 'child' }, { key: 'qty', names: ['qty'], cell: 'int', out: 'qty' }] },
  { table: 'basket_lines', entity: 'BasketLine', positions: ['pos'], pieces: [
    { key: 'basketUID', names: ['basketUID', 'korbUID'], cell: 'uuid', out: 'basket' }, { key: 'position', names: ['position', 'pos'], cell: 'int', out: 'pos' },
    { key: 'qty', names: ['qty'], cell: 'int', out: 'qty' }] },
  { table: 'project_lines', entity: 'ProjectLine', positions: ['pos'], pieces: [
    { key: 'projectUID', names: ['projectUID'], cell: 'uuid', out: 'project' }, { key: 'position', names: ['position'], cell: 'int', out: 'pos' },
    { key: 'qty', names: ['qty'], cell: 'int', out: 'qty' }, { key: 'assemblyPosition', names: ['assemblyPosition'], cell: 'int', out: 'assembly' },
    { key: 'stateRaw', names: ['stateRaw'], cell: 'text', out: 'state', fallback: 'need' }, { key: 'consumedDate', names: ['consumedDate'], cell: 'optdate', out: 'consumed' }] },
]
/** DatasetRows: table name to rows of string maps. The one shape both apps write to aside/ and read back. */
type Rows = Record<string, Record<string, string>[]>

const tableOf = (entity: string) => 'Z' + entity.toUpperCase()
const asideNames: Record<string, string> = { originJSON: '_origin', customRank: '_rank', sourceKey: '_source_key' }
const asideKey = (prop: Prop) => asideNames[prop.key] ?? prop.column
/** The key of an aside item row that holds the extra fields, as one JSON text of their own: an extra field named like a column (Status, Pos, Material) is no longer taken for that column. */
const extrasKey = '_extra'
/** Item.reservedColumns, as the aside rows name them: what DatasetFileEngine.fill reads as a property. In the old form (the Swift app's) the rest of a row is the item's extra fields. */
const reserved = new Set([...PROPS.filter((p) => p.key !== 'extraFieldsJSON').map(asideKey), extrasKey])

/** The extra fields of an aside item row: its own key when it has one, else (the old form) every key that is no property. */
function asideExtras(row: Record<string, string>): Record<string, string> {
  const own = row[extrasKey]
  if (own !== undefined) {
    try {
      const object = JSON.parse(own)
      if (object && typeof object === 'object' && !Array.isArray(object))
        return Object.fromEntries(Object.entries(object).map(([key, value]) => [key, typeof value === 'string' ? value : String(value)]))
    } catch { /* kept as an extra field below */ }
  }
  return Object.fromEntries(Object.entries(row).filter(([key]) => !reserved.has(key) || (key === extrasKey && own !== undefined)))
}

const whole = (text: string | undefined) => readNumber(text ?? '', { kind: 'whole' })
/** NumberText.parse: a comma counts as the decimal point. */
const decimal = (text: string | undefined) => readNumber(text ?? '', { kind: 'comma' }) ?? null
/** DatasetFileEngine.day: ISO 8601 with fractional seconds. */
const day = (since2001: number) => new Date(Math.round((since2001 + coreDataEpoch) * 1000)).toISOString()
const parseDay = (text: string | undefined) => {
  const time = Date.parse(text ?? '')
  return Number.isNaN(time) ? undefined : time / 1000 - coreDataEpoch
}
const uuidText = (bytes: Uint8Array | string | null) => {
  if (typeof bytes === 'string') return bytes
  if (!bytes || bytes.length !== 16) return ''
  const hex = Buffer.from(bytes).toString('hex').toUpperCase()
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`
}
/** DatasetFileEngine.stableUID: a UUID as it is, any other text a version 5 style UUID from its SHA-256, an empty text a new UUID. */
const uuidBytes = (text: string | undefined) => {
  const given = text ?? ''
  if (/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(given)) return Buffer.from(given.replaceAll('-', ''), 'hex')
  if (!given) return Buffer.from(randomUUID().replaceAll('-', ''), 'hex')
  const bytes = createHash('sha256').update(given, 'utf8').digest().subarray(0, 16)
  bytes[6] = (bytes[6] & 0x0f) | 0x50
  bytes[8] = (bytes[8] & 0x3f) | 0x80
  return Buffer.from(bytes)
}

type Resolved = { piece: Piece; column: string }
function related(db: DatabaseSync, spec: Related): { table: string; found: Resolved[] } | undefined {
  const table = tableOf(spec.entity)
  const have = columns(db, table)
  if (!have.size) return undefined
  const found = spec.pieces.flatMap((piece) => {
    const column = piece.names.map(upper).find((c) => have.has(c))
    return column ? [{ piece, column }] : []
  })
  return { table, found }
}
const positionClause = (spec: Related, found: Resolved[]) => {
  const held = spec.positions.map((out) => found.find((f) => f.piece.out === out)?.column)
  if (held.some((c) => !c)) throw new Error(`no position column in ${spec.entity}`)
  return held.map((c) => `${c} = ?`).join(' or ')
}

function rowOf(found: Resolved[], stored: Row): Record<string, string> {
  const out: Record<string, string> = {}
  for (const { piece, column } of found) {
    const value = stored[column]
    out[piece.out] = piece.cell === 'int' ? String(value ?? 0)
      : piece.cell === 'bool' ? (value ? 'true' : 'false')
      : piece.cell === 'date' ? day(Number(value ?? 0))
      : piece.cell === 'optdate' ? (value === null || value === undefined ? '' : day(Number(value)))
      : piece.cell === 'uuid' ? uuidText(value as Uint8Array | null)
      : String(value ?? '')
  }
  return out
}
function cellOf(piece: Piece, row: Record<string, string>): string | number | Uint8Array | null {
  const text = row[piece.out]
  switch (piece.cell) {
    case 'int': return whole(text) ?? decimal(text) ?? 0
    case 'bool': return text === 'true' ? 1 : 0
    case 'date': return parseDay(text) ?? Date.now() / 1000 - coreDataEpoch
    case 'optdate': return parseDay(text) ?? null
    case 'uuid': return uuidBytes(text)
    default: return text ?? piece.fallback ?? ''
  }
}

/** DatasetFileEngine.row for one item: every column as text, then status, stock limits, further pictures, rank, source key and origin, and its extra fields under their own key. */
function itemRow(db: DatabaseSync, position: number): Record<string, string> | undefined {
  const { mapped } = resolve(db, 'ZITEM')
  const select = Object.entries(mapped).map(([key, column]) => `${column} as "${key}"`).join(', ')
  const stored = db.prepare(`select ${select} from ZITEM where ${mapped.position} = ?`).get(position) as Row | undefined
  if (!stored) return undefined
  const row: Record<string, string> = {}
  for (const prop of PROPS) {
    if (prop.key === 'extraFieldsJSON') continue
    const value = stored[prop.key]
    row[asideKey(prop)] = prop.kind === 'text' ? String(value ?? '')
      : value === null || value === undefined ? (prop.kind === 'count' ? '0' : '') : String(value)
  }
  const extra = extrasOf(stored.extraFieldsJSON)
  if (Object.keys(extra).length) row[extrasKey] = JSON.stringify(sortedJSON(extra))
  return row
}

/** DatasetFileEngine.rows(touching:in:): the item and every row of the other tables that holds its position. */
function touching(db: DatabaseSync, position: number): Rows {
  const out: Rows = {}
  const item = itemRow(db, position)
  if (item) out.items = [item]
  for (const spec of RELATED) {
    const have = related(db, spec)
    if (!have) continue
    const select = have.found.map((f) => f.column).join(', ')
    const stored = db.prepare(`select ${select} from ${have.table} where ${positionClause(spec, have.found)}`).all(...spec.positions.map(() => position)) as Row[]
    if (stored.length) out[spec.table] = stored.map((r) => rowOf(have.found, r))
  }
  return out
}

const sortedJSON = (value: unknown): unknown =>
  Array.isArray(value) ? value.map(sortedJSON)
    : value && typeof value === 'object' ? Object.fromEntries(Object.entries(value).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)).map(([k, v]) => [k, sortedJSON(v)]))
    : value

/** AsideStore.folder: `aside` beside the attachments folder. All areas share it. */
const asideFolder = (dataset: Dataset) => path.join(path.dirname(path.join(root, dataset.attachments)), 'aside')
/** The aside folder is shared, so a file written here names its area at the end: pos_5_<time>@<area>.json. A file without it (the Swift app writes none) belongs to the first area. */
const asideTag = (dataset: Dataset) => `@${dataset.id}`
const asideOwner = (file: string) => file.match(/@([^@.]+)\.json$/)?.[1] ?? mainDataset.id

/**
 * The items lying in aside/ for this area, newest first: every pos_<n>_*.json of the area, read back into the shape of a live item.
 * Nothing caps the list; each entry's `aside` is the file that restoreItem takes.
 */
function binOf(dataset: Dataset, fields: Field[]) {
  const folder = asideFolder(dataset)
  if (!fs.existsSync(folder)) return []
  const images = path.join(root, dataset.images)
  const found: { aside: string; item: unknown }[] = []
  for (const file of fs.readdirSync(folder).filter((f) => /^pos_\d+_.*\.json$/.test(f) && asideOwner(f) === dataset.id).sort().reverse()) {
    let rows: Rows
    try { rows = JSON.parse(fs.readFileSync(path.join(folder, file), 'utf8')) } catch { continue }
    const row = rows.items?.[0]
    const position = whole(row?.Pos)
    if (!row || position === undefined) continue
    const values: Record<string, string | number> = {}
    const extra = asideExtras(row)
    for (const field of fields) {
      const prop = PROPS.find((p) => p.key === field.id)
      const raw = field.id.startsWith('extra:') ? extra[field.id.slice(6)] : prop ? row[asideKey(prop)] : undefined
      if (raw === undefined || raw === '') continue
      values[field.id] = prop && prop.kind !== 'text' ? (decimal(raw) ?? raw) : field.id.startsWith('extra:') ? typedExtra(field, raw)! : raw
    }
    let origin = ''
    try { origin = row._origin ? JSON.parse(row._origin).src ?? '' : '' } catch { /* unreadable origin stays empty */ }
    const image = row.Bilddatei ? path.join(images, row.Bilddatei) : ''
    found.push({
      aside: file,
      item: {
        id: String(position), values, origin, status: statusOf(row.Status), imagePath: image && fs.existsSync(image) ? image : undefined,
        stock: (rows.stock ?? []).map((e) => ({ at: e.date, who: e.who, text: e.text, delta: decimal(e.delta) ?? 0, after: decimal(e.after) ?? 0, reason: e.reason })),
      },
    })
  }
  return found
}

/** Inserts one item row with the Core Data bookkeeping; properties the store has no column for are left out. */
function insertItem(db: DatabaseSync, values: Record<string, string | number | null>) {
  const { mapped } = resolve(db, 'ZITEM')
  const stored: Record<string, string | number | null> = {}
  for (const [key, value] of Object.entries(values)) if (mapped[key]) stored[mapped[key]] = value
  insert(db, 'ZITEM', claimKey(db, 'Item'), stored)
}

const highest = (db: DatabaseSync) =>
  (db.prepare(`select max(${itemColumn(db, 'position')}) as max from ZITEM`).get() as { max: number | null }).max

/** ItemStore.add: the next position after the highest, status draft, the name and what the current filter holds. Every other property gets Item.init's default. */
export function addItem(datasetId: string, name: string, preset: Preset = {}): Result & { position?: number } {
  return refused(() => transaction(find(datasetId), (db) => {
    const position = (highest(db) ?? 0) + 1
    const values: Record<string, string | number | null> = {}
    for (const prop of PROPS) values[prop.key] = prop.kind === 'text' ? '' : prop.kind === 'count' ? 0 : null
    Object.assign(values, {
      position, name, statusRaw: 'draft',
      mainCategory: preset.group ?? '', subcategory: preset.subgroup ?? '', container: preset.place ?? '',
    })
    insertItem(db, values)
    return { position }
  }))
}

/** An entry as an import hands it over, and the columns it fills; a column that is no Item property is an extra field named like the column. */
type Imported = { id: string; values: Record<string, string | number>; origin: string }
type ImportField = { id: string; name: string; type?: string }

/**
 * Import creates: every row becomes its own item at the next position, active, with its origin. Values keep their text;
 * a number goes only into a number column, and text that is no number there is kept in an extra field named like the column.
 * Returns the positions it made, so that the import can be undone by deleting them.
 */
export function importRows(datasetId: string, fields: ImportField[], rows: Imported[]): Result & { positions?: number[] } {
  return refused(() => {
    const dataset = find(datasetId)
    const made = imported(dataset, fields, rows)
    // The columns the import made are the area's own from now on, with the type chosen for them.
    const known = new Set(dataset.columns.map((c) => c.name))
    const fresh = fields.flatMap((f): Column[] => {
      const name = f.id.startsWith('extra:') ? f.id.slice(6) : PROPS.some((p) => p.key === f.id && !HIDDEN.has(p.key)) ? '' : f.name
      return name && !known.has(name) && known.add(name) ? [{ name, type: typeOf(f.type) }] : []
    })
    if (fresh.length) updateEntry(datasetId, (entry) => { entry.columns = [...dataset.columns, ...fresh] })
    return made
  })
}

function imported(dataset: Dataset, fields: ImportField[], rows: Imported[]) {
  return transaction(dataset, (db) => {
    const positions: number[] = []
    let position = highest(db) ?? 0
    for (const row of rows) {
      const values: Record<string, string | number | null> = {}
      for (const prop of PROPS) values[prop.key] = prop.kind === 'text' ? '' : prop.kind === 'count' ? 0 : null
      const extra: Record<string, string> = {}
      for (const field of fields) {
        const value = row.values[field.id]
        if (value === undefined) continue
        const prop = PROPS.find((p) => p.key === field.id && !HIDDEN.has(p.key))
        if (!prop) extra[field.id.startsWith('extra:') ? field.id.slice(6) : field.name] = String(value)
        else if (prop.kind === 'text') values[prop.key] = String(value)
        else if (typeof value === 'number') values[prop.key] = value
        else extra[field.name] = value
      }
      position += 1
      positions.push(position)
      const at = new Date().toISOString().replace(/\.\d+Z$/, 'Z')
      const named = Object.fromEntries(fields.flatMap((f) => (row.values[f.id] === undefined ? [] : [[f.name, String(row.values[f.id])]])))
      const since = Object.fromEntries(Object.keys(named).map((name) => [name, at]))
      Object.assign(values, {
        position, statusRaw: 'active', extraFieldsJSON: extrasJSON(extra),
        originJSON: JSON.stringify(sortedJSON({ src: row.origin.includes('/') || !row.origin ? row.origin : 'datei/' + row.origin, at, values: named, since })),
      })
      insertItem(db, values)
    }
    return { positions }
  })
}

/** AsideStore.move: files between the attachments folder and aside/; one that is not there is skipped, one that cannot move is reported. */
function moveFiles(files: string[], from: string, to: string) {
  const failed: string[] = []
  for (const file of files) {
    const source = path.join(from, path.basename(file))
    if (!fs.existsSync(source)) continue
    try {
      fs.mkdirSync(to, { recursive: true })
      const target = path.join(to, path.basename(file))
      if (fs.existsSync(target)) throw new Error('exists')
      fs.renameSync(source, target)
    } catch { failed.push(file) }
  }
  return failed
}

/**
 * ItemStore.delete: whatever the status, keeps the rows that touch the position as aside/pos_<n>_<iso>@<area>.json (every name its own),
 * deletes the item with its relations, parts, basket lines, stock entries, project lines and attachments in one transaction,
 * and moves the attachment files into aside/. The aside file is written before the commit, so a failed write rolls the delete back.
 */
export function deleteItem(datasetId: string, position: number): Result & { aside?: string } {
  const dataset = find(datasetId)
  const folder = asideFolder(dataset)
  const attachments = path.join(root, dataset.attachments)
  let unmoved = 0
  const result = refused(() => {
    let file = ''
    let files: string[] = []
    transaction(dataset, (db) => {
      const kept = touching(db, position)
      const item = kept.items?.[0]
      if (!item) throw new Refusal('stash.error.positionGone', [String(position)])
      files = (kept.attachments ?? []).map((r) => r.file).filter(Boolean)
      for (const spec of RELATED) {
        const have = related(db, spec)
        if (have) db.prepare(`delete from ${have.table} where ${positionClause(spec, have.found)}`).run(...spec.positions.map(() => position))
      }
      db.prepare(`delete from ZITEM where ${itemColumn(db, 'position')} = ?`).run(position)
      const body = JSON.stringify(sortedJSON(kept), null, 2)
      file = path.join(folder, claimAside(folder, `pos_${position}_`, `${asideTag(dataset)}.json`, (target) => fs.writeFileSync(target, body, { flag: 'wx' })).name)
    })
    unmoved = moveFiles(files, attachments, folder).length
    return { aside: file }
  })
  return unmoved ? { ...result, error: { key: 'stash.media.attach.unremoved', args: [] } } : result
}

/** DatasetFileEngine.fill: an aside item row back to the item's properties. */
function itemValues(row: Record<string, string>): Record<string, string | number | null> {
  const values: Record<string, string | number | null> = {}
  for (const prop of PROPS) {
    if (prop.key === 'extraFieldsJSON') continue
    const text = row[asideKey(prop)]
    if (prop.key === 'statusRaw') values[prop.key] = text ?? 'active'
    else values[prop.key] = prop.kind === 'text' ? (text ?? '') : prop.kind === 'count' ? (whole(text) ?? decimal(text) ?? 0) : decimal(text)
  }
  values.extraFieldsJSON = extrasJSON(asideExtras(row))
  return values
}

/** DatasetFileEngine.rows(_:moving:to:): every position column that holds the old position now holds the new one. */
function moving(rows: Rows, from: number, to: number): Rows {
  const out: Rows = { ...rows }
  const held: Record<string, string[]> = { items: ['Pos'], ...Object.fromEntries(RELATED.map((r) => [r.table, r.positions])) }
  for (const [table, names] of Object.entries(held)) {
    out[table] = (rows[table] ?? []).map((row) => {
      const copy = { ...row }
      for (const name of names) if (copy[name] === String(from)) copy[name] = String(to)
      return copy
    })
  }
  return out
}

/**
 * ItemStore.restore: takes an aside file back. The item keeps its position, or gets the highest plus one when that is taken by now.
 * Rows come back with fresh keys, the attachment files move back and the aside file goes. Returns the position it has now and the one it had.
 */
export function restoreItem(datasetId: string, asideFile: string): Result & { position?: number; was?: number; unmoved?: string[] } {
  const dataset = find(datasetId)
  const folder = asideFolder(dataset)
  const note = path.join(folder, path.basename(asideFile))
  return refused(() => {
    let rows: Rows
    try { rows = JSON.parse(fs.readFileSync(note, 'utf8')) } catch { throw new Refusal('stash.item.unrestored') }
    const was = whole(rows.items?.[0]?.Pos)
    if (was === undefined) throw new Refusal('stash.item.unrestored')
    const placed = transaction(dataset, (db) => {
      const taken = db.prepare(`select count(*) as n from ZITEM where ${itemColumn(db, 'position')} = ?`).get(was) as { n: number }
      const free = taken.n ? (highest(db) ?? was) + 1 : was
      const out = free === was ? rows : moving(rows, was, free)
      for (const row of out.items ?? []) {
        const position = whole(row.Pos)
        if (position !== undefined) insertItem(db, { ...itemValues(row), position })
      }
      for (const spec of RELATED) {
        const have = related(db, spec)
        for (const row of out[spec.table] ?? []) {
          if (!have) throw new Error('no table for ' + spec.entity)
          insert(db, have.table, claimKey(db, spec.entity), Object.fromEntries(have.found.map((f) => [f.column, cellOf(f.piece, row)])))
        }
      }
      return { free, files: (out.attachments ?? []).map((r) => r.file).filter(Boolean) }
    })
    // The item is back whatever happens to its files: one that cannot move stays in aside/ and is named.
    const unmoved = moveFiles(placed.files, folder, path.join(root, dataset.attachments))
    fs.rmSync(note, { force: true })
    return { position: placed.free, was, unmoved }
  })
}

// Whole areas and the photo: DatasetShelf.create, remove and restore, the columns an area shows, and ImageStore.

const asideRoot = () => path.join(root, 'aside')

/**
 * DatasetShelf.create: a new area gets the id's first eight characters, a store of its own (Datensatz-<id>.store) and its entry in datasets.json.
 * The store takes its layout from the first area's store (tables, indexes and the model's metadata; no rows), the way SwiftData lays out the same model.
 */
export function addDataset(_requested: string, pack: string, name: string): Result & { dataset?: string } {
  return refused(() => {
    const id = randomUUID().slice(0, 8).toLowerCase()
    const store = `Datensatz-${id}.store`
    const target = path.join(root, store)
    if (fs.existsSync(target)) throw new Error('store exists: ' + store)
    // The shape comes from any area's store that exists; with none left, from the model this file reads (shapeOf).
    const template = datasets().map((d) => path.join(root, d.store)).find((file) => fs.existsSync(file))
    const from = template ? new DatabaseSync(template, { readOnly: true }) : undefined
    let to: DatabaseSync | undefined
    try {
      to = new DatabaseSync(target)
      to.exec('PRAGMA journal_mode=WAL')
      if (!from) shapeOf(to)
      else {
        const made = from.prepare("select sql from sqlite_master where sql is not null and name not like 'sqlite_%' order by case type when 'table' then 0 else 1 end, rowid").all() as { sql: string }[]
        for (const { sql } of made) to.exec(sql)
        for (const table of ['Z_PRIMARYKEY', 'Z_METADATA', 'Z_MODELCACHE']) {
          if (!columns(from, table).size) continue
          for (const row of from.prepare(`select * from ${table}`).all() as Row[]) {
            if (table === 'Z_PRIMARYKEY') row.Z_MAX = 0
            const names = Object.keys(row)
            to.prepare(`insert into ${table} (${names.join(', ')}) values (${names.map(() => '?').join(', ')})`).run(...(Object.values(row) as (string | number | Uint8Array | null)[]))
          }
        }
      }
    } catch (error) {
      to?.close()
      to = undefined
      for (const suffix of ['', '-wal', '-shm']) fs.rmSync(target + suffix, { force: true })
      throw error
    } finally {
      to?.close()
      from?.close()
    }
    try {
      writeSaved([...readSaved(), { id, name, mark: markOf(name), store, packs: pack ? [pack] : [] }])
    } catch (error) {
      for (const suffix of ['', '-wal', '-shm']) fs.rmSync(target + suffix, { force: true })
      throw error
    }
    return { dataset: id }
  })
}

/** What an area owns next to datasets.json, relative to the support folder: its store, its pictures and files, its profile and its sync folder. */
const owned = (dataset: Dataset) => [dataset.store, dataset.store + '-shm', dataset.store + '-wal', dataset.images, dataset.attachments, `Profile/${dataset.id}.json`, `Abgleich/${dataset.id}`]

/**
 * The store of an area when no area has one to copy: the tables the app reads and writes (the Item properties, the relations, stock entries,
 * attachments, parts, basket lines and project lines) with the Core Data bookkeeping columns and Z_PRIMARYKEY. The model's own metadata (Z_METADATA) is
 * not known here and stays empty, so Swift may rebuild or refuse such a store; the models this file never touches (baskets, checkouts, projects) are not in it.
 */
function shapeOf(db: DatabaseSync) {
  const kinds: Record<Cell, string> = { text: 'VARCHAR', int: 'INTEGER', bool: 'INTEGER', date: 'TIMESTAMP', optdate: 'TIMESTAMP', uuid: 'BLOB' }
  const tables: { entity: string; columns: [string, string][] }[] = [
    { entity: 'Item', columns: PROPS.map((p): [string, string] => [upper(p.key), p.kind === 'text' ? 'VARCHAR' : p.kind === 'count' ? 'INTEGER' : 'FLOAT']) },
    ...RELATED.map((r) => ({ entity: r.entity, columns: r.pieces.map((piece): [string, string] => [upper(piece.names[0]), kinds[piece.cell]]) })),
  ].sort((a, b) => (a.entity < b.entity ? -1 : 1))
  db.exec('CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER PRIMARY KEY, Z_NAME VARCHAR, Z_SUPER INTEGER, Z_MAX INTEGER)')
  db.exec('CREATE TABLE Z_METADATA (Z_VERSION INTEGER PRIMARY KEY, Z_UUID VARCHAR(255), Z_PLIST BLOB)')
  db.exec('CREATE TABLE Z_MODELCACHE (Z_CONTENT BLOB)')
  tables.forEach((table, index) => {
    db.exec(`CREATE TABLE ${tableOf(table.entity)} ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ${table.columns.map(([name, type]) => `${name} ${type}`).join(', ')} )`)
    db.prepare('INSERT INTO Z_PRIMARYKEY VALUES (?, ?, 0, 0)').run(index + 1, table.entity)
  })
  db.exec(`CREATE UNIQUE INDEX Z_Item_UNIQUE_position ON ZITEM (${upper('position')} COLLATE BINARY ASC)`)
}

/** DatasetShelf.remove, but aside instead of the Trash: everything the area owns moves into aside/area_<id>_<time>/, with its entry in area.json, so restoreDataset takes it back. */
export function removeDataset(id: string): Result & { aside?: string } {
  return refused(() => {
    const dataset = find(id)
    const saved = readSaved()
    // The first area may have no entry in the list yet (no list at all): then it is written out for the aside file.
    const entry = saved.find((d) => d.id === id) ?? { id, name: dataset.name, mark: dataset.mark, store: dataset.store, packs: dataset.packs }
    if (!saved.some((d) => d.id === id) && fs.existsSync(datasetsFile())) throw new Error('no dataset ' + id)
    const { name, made: folder } = claimAside(asideRoot(), `area_${id}_`, '', (target) => (fs.mkdirSync(target), target))
    const moved: string[] = []
    const back = () => { for (const rel of moved.reverse()) fs.renameSync(path.join(folder, rel), path.join(root, rel)) }
    fs.writeFileSync(path.join(folder, 'area.json'), JSON.stringify(entry, null, 2))
    try {
      for (const rel of owned(dataset)) {
        if (!fs.existsSync(path.join(root, rel))) continue
        fs.mkdirSync(path.dirname(path.join(folder, rel)), { recursive: true })
        fs.renameSync(path.join(root, rel), path.join(folder, rel))
        moved.push(rel)
      }
      writeSaved(saved.filter((d) => d.id !== id))
    } catch (error) {
      back()
      throw error
    }
    return { aside: name }
  })
}

/** Takes back what removeDataset or changeColumns put aside: an area with everything it owned, or the change of its columns (and only that) undone. */
export function restoreDataset(aside: string): Result & { dataset?: string } {
  return refused(() => {
    const name = path.basename(aside)
    const note = path.join(asideRoot(), name)
    if (name.startsWith('columns_') && name.endsWith('.json')) {
      let kept: ColumnUndo & { items?: Record<string, string> }
      try { kept = JSON.parse(fs.readFileSync(note, 'utf8')) } catch { throw new Refusal('stash.item.unrestored') }
      transaction(find(kept.dataset), (db) => {
        const where = itemColumn(db, 'position')
        const column = itemColumn(db, 'extraFieldsJSON')
        // The old form of this file holds every item's extra fields as they were: it puts them all back.
        if (kept.items) {
          for (const [position, raw] of Object.entries(kept.items)) db.prepare(`update ZITEM set ${column} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(raw, Number(position))
          return
        }
        const back = new Map(kept.renamed.map(([from, to]) => [to, from]))
        const added = new Set(kept.added)
        for (const row of db.prepare(`select ${where} as pos, ${column} as json from ZITEM`).all() as { pos: number; json: unknown }[]) {
          const extra = extrasOf(row.json)
          const next: Record<string, string> = {}
          for (const [key, value] of Object.entries(extra)) {
            if (added.has(key)) continue
            const target = back.get(key)
            // A name that another, untouched extra field holds by now is not taken over.
            next[target !== undefined && !(target in extra && !back.has(target)) ? target : key] = value
          }
          for (const [key, byPosition] of Object.entries(kept.removed)) if (String(row.pos) in byPosition && !(key in next)) next[key] = byPosition[String(row.pos)]
          if (extrasJSON(next) !== extrasJSON(extra)) db.prepare(`update ZITEM set ${column} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(extrasJSON(next), row.pos)
        }
        if (kept.columns) updateEntry(kept.dataset, (entry) => { if (kept.columns!.length) entry.columns = kept.columns; else delete entry.columns })
      })
      fs.rmSync(note, { force: true })
      return { dataset: kept.dataset }
    }
    let entry: Row
    try { entry = JSON.parse(fs.readFileSync(path.join(note, 'area.json'), 'utf8')) } catch { throw new Refusal('stash.item.unrestored') }
    const saved = readSaved()
    const id = String(entry.id)
    if (saved.some((d) => d.id === id || d.store === entry.store)) throw new Refusal('stash.item.unrestored')
    const dataset = { id, store: String(entry.store), images: id === mainDataset.id ? 'Images' : `Images-${id}`, attachments: id === mainDataset.id ? 'Attachments' : `Attachments-${id}` } as Dataset
    const moved: string[] = []
    try {
      for (const rel of owned(dataset)) {
        if (!fs.existsSync(path.join(note, rel))) continue
        fs.mkdirSync(path.dirname(path.join(root, rel)), { recursive: true })
        fs.renameSync(path.join(note, rel), path.join(root, rel))
        moved.push(rel)
      }
      writeSaved(id === mainDataset.id ? [entry, ...saved] : [...saved, entry])
    } catch (error) {
      for (const rel of moved.reverse()) fs.renameSync(path.join(root, rel), path.join(note, rel))
      throw error
    }
    fs.rmSync(note, { recursive: true, force: true })
    return { dataset: id }
  })
}

/** What changeColumns puts aside: the inverse of the change, so that taking it back touches only what the change touched. */
type ColumnUndo = {
  dataset: string
  /** [from, to] of every extra field the change renamed. */
  renamed: [string, string][]
  /** The extra fields the change made. */
  added: string[]
  /** The extra fields the change took away: name, then position, then the value the item held. */
  removed: Record<string, Record<string, string>>
  /** The extra columns the area defined before. */
  columns: Column[]
}

/**
 * Changes the columns an area shows. The Item properties are the model's and stay as they are; the extra fields are the area's own:
 * a column that is gone is taken from every item, a renamed one is renamed on every item, a new one is made on every item (empty).
 * The area's extra columns (name and type, in order) are stored with its entry in datasets.json, so a column no item holds stays.
 * aside/columns_<id>_<time>.json holds the inverse change (what was renamed, made, and the values of what was taken away); restoreDataset applies that and nothing else.
 */
export function changeColumns(datasetId: string, fields: { id: string; name: string; type?: string }[]): Result & { aside?: string } {
  return refused(() => {
    const dataset = find(datasetId)
    return transaction(dataset, (db) => {
      const where = itemColumn(db, 'position')
      const column = itemColumn(db, 'extraFieldsJSON')
      const items = (db.prepare(`select ${where} as pos, ${column} as json from ZITEM`).all() as { pos: number; json: unknown }[])
        .map((r) => ({ pos: r.pos, raw: storedText(r.json), extra: extrasOf(r.json) }))
      const keys = new Set(items.flatMap((i) => Object.keys(i.extra)))
      const wanted = new Map<string, string>()
      const added: string[] = []
      const defined = new Map<string, FieldType>()
      for (const f of fields) {
        if (PROPS.some((p) => p.key === f.id)) continue
        const extra = f.id.startsWith('extra:')
        const name = (extra && !f.name.trim() ? f.id.slice(6) : f.name.trim())
        if (extra) wanted.set(f.id.slice(6), f.name.trim())
        else added.push(name)
        if (name && !defined.has(name)) defined.set(name, typeOf(f.type))
      }
      const renamed = new Map([...wanted].filter(([old, next]) => keys.has(old) && next && next !== old))
      const removed = new Set([...keys].filter((k) => !wanted.has(k)))
      const staying = new Set([...keys].filter((k) => !removed.has(k) && !renamed.has(k)))
      for (const next of [...renamed.values(), ...added]) if (staying.has(next) && !added.includes(next)) throw new Refusal('stash.error.fieldExists', [next])
      const adding = added.filter((name) => name && !keys.has(name) && ![...renamed.values()].includes(name))
      const columns = [...defined].map(([name, type]) => ({ name, type }))
      const changedColumns = JSON.stringify(columns) !== JSON.stringify(dataset.columns)
      if (!removed.size && !renamed.size && !adding.length && !changedColumns) return {}
      const undo: ColumnUndo = {
        dataset: datasetId, renamed: [...renamed], added: adding, columns: dataset.columns,
        removed: Object.fromEntries([...removed].map((key) => [key, Object.fromEntries(items.filter((i) => key in i.extra).map((i) => [String(i.pos), i.extra[key]]))])),
      }
      const body = JSON.stringify(undo, null, 2)
      const { name: aside } = claimAside(asideRoot(), `columns_${datasetId}_`, '.json', (target) => fs.writeFileSync(target, body, { flag: 'wx' }))
      for (const item of items) {
        const next: Record<string, string> = {}
        for (const [key, value] of Object.entries(item.extra)) {
          if (removed.has(key)) continue
          next[renamed.get(key) ?? key] = value
        }
        for (const name of adding) next[name] = ''
        const json = extrasJSON(next)
        if (json !== item.raw) db.prepare(`update ZITEM set ${column} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(json, item.pos)
      }
      if (changedColumns) updateEntry(datasetId, (entry) => { if (columns.length) entry.columns = columns; else delete entry.columns })
      return { aside }
    })
  })
}

/** ImageStore.importImage(position:tag:) with the tag "custom", or, without a picture, an empty imageFile as ItemEditorView does; the old file stays in Images. */
export function setImage(datasetId: string, position: number, picture: { name: string; bytes: Uint8Array } | undefined): Result & { was?: string; now?: string } {
  return refused(() => {
    const dataset = find(datasetId)
    const images = path.join(root, dataset.images)
    let file = ''
    if (picture) {
      const suffix = path.extname(picture.name).slice(1).toLowerCase().replace(/[^a-z0-9]/g, '') || 'png'
      file = `pos_${position}_custom_${Math.floor(Date.now() / 1000)}_${randomUUID().slice(0, 4)}.${suffix}`
      fs.mkdirSync(images, { recursive: true })
      fs.writeFileSync(path.join(images, file), picture.bytes)
    }
    try {
      const was = transaction(dataset, (db) => {
        const where = itemColumn(db, 'position')
        const column = itemColumn(db, 'imageFile')
        const before = db.prepare(`select ${column} as file from ZITEM where ${where} = ?`).get(position) as { file: unknown } | undefined
        if (!before) throw new Refusal('stash.error.positionGone', [String(position)])
        db.prepare(`update ZITEM set ${column} = ?, Z_OPT = Z_OPT + 1 where ${where} = ?`).run(file, position)
        return storedText(before.file)
      })
      return { was, now: file }
    } catch (error) {
      if (file) fs.rmSync(path.join(images, file), { force: true })
      throw error
    }
  })
}

/** Puts a picture file that is already in the images folder back on an entry (taking a change of picture back), or none with ''. */
export function setImageFile(datasetId: string, position: number, file: string): Result {
  return refused(() => {
    const dataset = find(datasetId)
    if (file && !fs.existsSync(path.join(root, dataset.images, path.basename(file)))) throw new Refusal('stash.item.unrestored')
    transaction(dataset, (db) => {
      const done = db.prepare(`update ZITEM set ${itemColumn(db, 'imageFile')} = ?, Z_OPT = Z_OPT + 1 where ${itemColumn(db, 'position')} = ?`).run(path.basename(file), position)
      if (!done.changes) throw new Refusal('stash.error.positionGone', [String(position)])
    })
  })
}
