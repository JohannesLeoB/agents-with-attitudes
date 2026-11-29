// What the main process (and the browser's sample adapter) hand the Knowledge area: a knowledge set is a pack folder
// in the layout of the knowledge branch: atoms/**.jsonl, sources/*.jsonl, concepts/*.jsonl.
// Records are kept as they are: a field the schema does not know stays on the record, a field of the wrong type keeps its raw value (or stays empty when it
// is no plain value) and is reported with its name. Only a line that is no JSON object with an id is left out.

export type AtomValue = { start?: number; min?: number; max?: number; unit?: string }
export type AtomSource = { id: string; locator?: string }
export type AtomLink = { rel: string; to: string }

/** One atom line. Only the id is required here; the schema's other fields are read leniently, unknown ones stay. */
export type Atom = {
  id: string
  kind?: string
  domain?: string
  concepts?: string[]
  statement_en?: string
  statement_de?: string
  value?: AtomValue
  condition?: string
  formula?: string
  applies_to?: string[]
  rule?: string
  stage?: string
  status?: string
  evidence?: string
  sources?: AtomSource[]
  links?: AtomLink[]
  proposed_by?: string
  decided_by?: string
  added?: string
  checked?: string
  note?: string
  [unknown: string]: unknown
}

/** One line of sources.jsonl. */
export type Source = {
  id: string
  kind?: string
  publisher?: string
  title?: string
  edition?: string
  location?: string
  trust?: string
  added?: string
  note?: string
  [unknown: string]: unknown
}

/** One line of concepts.jsonl. */
export type Concept = {
  id: string
  label_en?: string
  label_de?: string
  synonyms_en?: string[]
  synonyms_de?: string[]
  broader?: string
  definition_en?: string
  definition_de?: string
  [unknown: string]: unknown
}

/** What was found in a line. `json`, `shape` (no object with an id), `duplicate` and `read` leave the line out; `type` is a field of the wrong type: the record stays and `field` names it (nested ones as "value.start", "sources.0.id"). A file that could not be read has line 0. */
export type Problem = { file: string; line: number; reason: 'json' | 'shape' | 'duplicate' | 'read' | 'type'; field?: string }

/** One pack folder with knowledge in it. */
export type KnowledgeSet = { id: string; atoms: Atom[]; sources: Source[]; concepts: Concept[]; problems: Problem[] }

type Json = Record<string, unknown>
const isObject = (value: unknown): value is Json => typeof value === 'object' && value !== null && !Array.isArray(value)
/** A plain value that can be shown as it is: text, number, flag or null. */
const plain = (value: unknown) => value === null || ['string', 'number', 'boolean'].includes(typeof value)

/** The type a field is read as. `list` is a list of objects, `object` one object, each with its own fields. */
type Spec = 'text' | 'texts' | 'number' | { list: Record<string, Spec> } | { object: Record<string, Spec> }
const texts = (keys: string[]): Record<string, Spec> => Object.fromEntries(keys.map((key) => [key, 'text' as Spec]))

/** The fields each record type is read as; fields not named here are not looked at. */
export const specs: Record<'atom' | 'source' | 'concept', Record<string, Spec>> = {
  atom: {
    ...texts(['kind', 'domain', 'statement_en', 'statement_de', 'condition', 'formula', 'rule', 'stage', 'status', 'evidence', 'proposed_by', 'decided_by', 'added', 'checked', 'note']),
    concepts: 'texts',
    applies_to: 'texts',
    sources: { list: { id: 'text', locator: 'text' } },
    links: { list: { rel: 'text', to: 'text' } },
    value: { object: { start: 'number', min: 'number', max: 'number', unit: 'text' } },
  },
  source: texts(['kind', 'publisher', 'title', 'edition', 'location', 'trust', 'added', 'note']),
  concept: { ...texts(['label_en', 'label_de', 'broader', 'definition_en', 'definition_de']), synonyms_en: 'texts', synonyms_de: 'texts' },
}

/** Checks one value against its spec. Returns what stays (`undefined` removes the field) and reports each field that is of the wrong type. */
function fit(value: unknown, spec: Spec, field: string, report: (field: string) => void): unknown {
  if (value === undefined) return undefined
  if (spec === 'text') {
    if (typeof value === 'string') return value
    report(field)
    return plain(value) ? value : undefined
  }
  if (spec === 'number') {
    if (typeof value === 'number') return value
    report(field)
    return plain(value) ? value : undefined
  }
  if (spec === 'texts') {
    if (Array.isArray(value)) {
      const kept = value.flatMap((entry, index) => {
        if (typeof entry === 'string') return [entry]
        report(`${field}.${index}`)
        return plain(entry) ? [entry] : []
      })
      return kept
    }
    report(field)
    return plain(value) ? value : undefined
  }
  const fields = 'list' in spec ? spec.list : spec.object
  const record = (entry: unknown, at: string) => {
    if (!isObject(entry)) {
      report(at)
      return undefined
    }
    const next: Json = { ...entry }
    for (const [key, kind] of Object.entries(fields)) {
      const fitted = fit(entry[key], kind, `${at}.${key}`, report)
      if (fitted === undefined) delete next[key]
      else next[key] = fitted
    }
    return next
  }
  if ('object' in spec) return record(value, field)
  if (!Array.isArray(value)) {
    report(field)
    return undefined
  }
  return value.flatMap((entry, index) => {
    const kept = record(entry, `${field}.${index}`)
    return kept ? [kept] : []
  })
}

/** Reads one jsonl text. A line that is not JSON, not an object with an id (text or number), or whose id came before is reported and left out; blank lines are no lines. A leading BOM is dropped. A field of the wrong type is reported with its name and the record stays. `seen` holds the ids taken so far in the set. */
export function parseJsonl<T extends { id: string }>(content: string, file: string, spec: Record<string, Spec>, seen: Set<string> = new Set()): { records: T[]; problems: Problem[] } {
  const records: T[] = []
  const problems: Problem[] = []
  content.replace(/^\uFEFF/, '').split(/\r?\n/).forEach((raw, index) => {
    if (!raw.trim()) return
    let value: unknown
    try {
      value = JSON.parse(raw)
    } catch {
      problems.push({ file, line: index + 1, reason: 'json' })
      return
    }
    const named = isObject(value) && (typeof value.id === 'number' || (typeof value.id === 'string' && value.id !== ''))
    if (!isObject(value) || !named) {
      problems.push({ file, line: index + 1, reason: 'shape' })
      return
    }
    const key = String(value.id)
    if (seen.has(key)) {
      problems.push({ file, line: index + 1, reason: 'duplicate' })
      return
    }
    seen.add(key)
    const record: Json = { ...value }
    const report = (field: string) => problems.push({ file, line: index + 1, reason: 'type', field })
    if (typeof value.id !== 'string') report('id')
    for (const [name, kind] of Object.entries(spec)) {
      const fitted = fit(value[name], kind, name, report)
      if (fitted === undefined) delete record[name]
      else record[name] = fitted
    }
    records.push(record as T)
  })
  return { records, problems }
}

const atomsFolder = 'atoms/'
const sourcesFolder = 'sources/'
const conceptsFolder = 'concepts/'
/** The files of a set that are read, relative to its folder: every `.jsonl` below `atoms/` (nested too), `sources/` and `concepts/`. */
export const knowledgeFiles = { atomsFolder, sourcesFolder, conceptsFolder }

/** Builds a set from the texts of its files, keyed by path relative to the set ("atoms/board.jsonl", "atoms/kitchen/board.jsonl"); `null` marks a file that exists but could not be read. Main and the sample share this. Without an atoms file there is no set. */
export function assembleKnowledge(id: string, files: Record<string, string | null>): KnowledgeSet | undefined {
  const under = (folder: string) => Object.keys(files).filter((path) => path.startsWith(folder) && path.endsWith('.jsonl')).sort()
  const atomFiles = under(atomsFolder)
  if (!atomFiles.length) return undefined
  const problems: Problem[] = []
  const take = <T extends { id: string }>(paths: string[], spec: Record<string, Spec>) => {
    const seen = new Set<string>()
    return paths.flatMap((path) => {
      const content = files[path]
      if (content === null) {
        problems.push({ file: path, line: 0, reason: 'read' })
        return []
      }
      const parsed = parseJsonl<T>(content ?? '', path, spec, seen)
      problems.push(...parsed.problems)
      return parsed.records
    })
  }
  const atoms = take<Atom>(atomFiles, specs.atom)
  const sources = take<Source>(under(sourcesFolder), specs.source)
  const concepts = take<Concept>(under(conceptsFolder), specs.concept)
  return { id, atoms, sources, concepts, problems }
}
