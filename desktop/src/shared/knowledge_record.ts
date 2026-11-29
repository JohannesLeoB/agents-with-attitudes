// What the main process (and the browser's sample adapter) hand the Knowledge area: a knowledge set is a pack folder
// in the layout of the knowledge branch: atoms/*.jsonl, sources/sources.jsonl, concepts/concepts.jsonl.
// Records are kept as they are: a field the schema does not know stays on the record. A bad line is skipped and reported.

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

/** A line that was not taken: the file it was in (relative to the set), its number from 1 (0 for a whole file), and why: not JSON, not the shape of its record type, an id seen before in the set, or a file that could not be read. */
export type Problem = { file: string; line: number; reason: 'json' | 'shape' | 'duplicate' | 'read' }

/** One pack folder with knowledge in it. */
export type KnowledgeSet = { id: string; atoms: Atom[]; sources: Source[]; concepts: Concept[]; problems: Problem[] }

type Json = Record<string, unknown>
const isObject = (value: unknown): value is Json => typeof value === 'object' && value !== null && !Array.isArray(value)
const absent = (value: unknown) => value === undefined
const text = (value: unknown) => absent(value) || typeof value === 'string'
const texts = (value: unknown) => absent(value) || (Array.isArray(value) && value.every((entry) => typeof entry === 'string'))
const number = (value: unknown) => absent(value) || typeof value === 'number'
const objects = (value: unknown, each: (entry: Json) => boolean) => absent(value) || (Array.isArray(value) && value.every((entry) => isObject(entry) && each(entry)))
const allText = (record: Json, keys: string[]) => keys.every((key) => text(record[key]))

/** Whether a line has the shape of its record type: the fields the area reads are of the type it reads them as. Unknown fields are not looked at. */
export const shapes = {
  atom: (r: Json) =>
    allText(r, ['kind', 'domain', 'statement_en', 'statement_de', 'condition', 'formula', 'rule', 'stage', 'status', 'evidence', 'proposed_by', 'decided_by', 'added', 'checked', 'note']) &&
    texts(r.concepts) &&
    texts(r.applies_to) &&
    objects(r.sources, (source) => typeof source.id === 'string' && text(source.locator)) &&
    objects(r.links, (link) => typeof link.rel === 'string' && typeof link.to === 'string') &&
    (absent(r.value) || (isObject(r.value) && number(r.value.start) && number(r.value.min) && number(r.value.max) && text(r.value.unit))),
  source: (r: Json) => allText(r, ['kind', 'publisher', 'title', 'edition', 'location', 'trust', 'added', 'note']),
  concept: (r: Json) => allText(r, ['label_en', 'label_de', 'broader', 'definition_en', 'definition_de']) && texts(r.synonyms_en) && texts(r.synonyms_de),
}

/** Reads one jsonl text. A line that is not JSON, not an object with a string id, not of the record's shape, or whose id came before is reported and left out; blank lines are no lines. A leading BOM is dropped. `seen` holds the ids taken so far in the set. */
export function parseJsonl<T extends { id: string }>(content: string, file: string, shape: (record: Json) => boolean, seen: Set<string> = new Set()): { records: T[]; problems: Problem[] } {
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
    if (!isObject(value) || typeof value.id !== 'string' || !value.id || !shape(value)) {
      problems.push({ file, line: index + 1, reason: 'shape' })
      return
    }
    if (seen.has(value.id)) {
      problems.push({ file, line: index + 1, reason: 'duplicate' })
      return
    }
    seen.add(value.id)
    records.push(value as T)
  })
  return { records, problems }
}

const sourcesFile = 'sources/sources.jsonl'
const conceptsFile = 'concepts/concepts.jsonl'
const atomsFolder = 'atoms/'
/** The files of a set that are read, relative to its folder: every `atoms/*.jsonl`, then these two. */
export const knowledgeFiles = { sources: sourcesFile, concepts: conceptsFile, atomsFolder }

/** Builds a set from the texts of its files, keyed by path relative to the set ("atoms/board.jsonl"); `null` marks a file that exists but could not be read. Main and the sample share this. Without an atoms file there is no set. */
export function assembleKnowledge(id: string, files: Record<string, string | null>): KnowledgeSet | undefined {
  const atomFiles = Object.keys(files).filter((path) => path.startsWith(atomsFolder) && path.endsWith('.jsonl')).sort()
  if (!atomFiles.length) return undefined
  const problems: Problem[] = []
  const take = <T extends { id: string }>(paths: string[], shape: (record: Json) => boolean) => {
    const seen = new Set<string>()
    return paths.flatMap((path) => {
      const content = files[path]
      if (content === null) {
        problems.push({ file: path, line: 0, reason: 'read' })
        return []
      }
      const parsed = parseJsonl<T>(content ?? '', path, shape, seen)
      problems.push(...parsed.problems)
      return parsed.records
    })
  }
  const atoms = take<Atom>(atomFiles, shapes.atom)
  const sources = take<Source>([sourcesFile], shapes.source)
  const concepts = take<Concept>([conceptsFile], shapes.concept)
  return { id, atoms, sources, concepts, problems }
}
