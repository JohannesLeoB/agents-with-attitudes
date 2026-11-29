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

/** A line that was not taken: the file it was in (relative to the set), its number from 1, and why. */
export type Problem = { file: string; line: number; reason: 'json' | 'shape' }

/** One pack folder with knowledge in it. */
export type KnowledgeSet = { id: string; atoms: Atom[]; sources: Source[]; concepts: Concept[]; problems: Problem[] }

const isObject = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null && !Array.isArray(value)

/** Reads one jsonl text. A line that is not JSON, or not an object with a string id, is reported and left out; blank lines are no lines. */
export function parseJsonl<T extends { id: string }>(text: string, file: string): { records: T[]; problems: Problem[] } {
  const records: T[] = []
  const problems: Problem[] = []
  text.split(/\r?\n/).forEach((raw, index) => {
    if (!raw.trim()) return
    let value: unknown
    try {
      value = JSON.parse(raw)
    } catch {
      problems.push({ file, line: index + 1, reason: 'json' })
      return
    }
    if (!isObject(value) || typeof value.id !== 'string' || !value.id) {
      problems.push({ file, line: index + 1, reason: 'shape' })
      return
    }
    records.push(value as T)
  })
  return { records, problems }
}

const sourcesFile = 'sources/sources.jsonl'
const conceptsFile = 'concepts/concepts.jsonl'
const atomsFolder = 'atoms/'
/** The files of a set that are read, relative to its folder: every `atoms/*.jsonl`, then these two. */
export const knowledgeFiles = { sources: sourcesFile, concepts: conceptsFile, atomsFolder }

/** Builds a set from the texts of its files, keyed by path relative to the set ("atoms/board.jsonl"). Main and the sample share this. Without an atoms file there is no set. */
export function assembleKnowledge(id: string, files: Record<string, string>): KnowledgeSet | undefined {
  const atomFiles = Object.keys(files).filter((path) => path.startsWith(atomsFolder) && path.endsWith('.jsonl')).sort()
  if (!atomFiles.length) return undefined
  const problems: Problem[] = []
  const take = <T extends { id: string }>(path: string) => {
    const parsed = parseJsonl<T>(files[path] ?? '', path)
    problems.push(...parsed.problems)
    return parsed.records
  }
  const atoms = atomFiles.flatMap((path) => take<Atom>(path))
  const sources = take<Source>(sourcesFile)
  const concepts = take<Concept>(conceptsFile)
  return { id, atoms, sources, concepts, problems }
}
