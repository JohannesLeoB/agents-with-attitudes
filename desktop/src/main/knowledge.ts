// Reads the knowledge sets: every folder under the packs folder that holds atoms/**.jsonl (the layout of the knowledge branch,
// so the branch can be cloned into such a folder); every .jsonl in atoms/ (nested), sources/ and concepts/ is read. Read only; a file that cannot be read is reported, a bad line is reported by the shared reader.
import fs from 'node:fs'
import path from 'node:path'
import { assembleKnowledge, knowledgeFiles, type KnowledgeSet } from '../shared/knowledge_record'
import { support } from './sqlite'

const packsRoot = path.join(support, 'packs')

/** The text of a file; `undefined` when it is not there, `null` when it is there and cannot be read (a directory, no permission). */
const text = (file: string): string | null | undefined => {
  try {
    return fs.readFileSync(file, 'utf8')
  } catch (error) {
    return (error as NodeJS.ErrnoException).code === 'ENOENT' ? undefined : null
  }
}

/** Every `.jsonl` below a folder, nested ones too, as paths relative to the pack folder with "/" (a folder that is not there has none). */
function jsonlBelow(folder: string, relative: string): string[] {
  let entries: fs.Dirent[] = []
  try {
    entries = fs.readdirSync(path.join(folder, relative), { withFileTypes: true })
  } catch {
    return []
  }
  return entries.flatMap((entry) => {
    const next = relative + entry.name
    if (entry.isDirectory() || (entry.isSymbolicLink() && isDirectory(path.join(folder, next)))) return jsonlBelow(folder, next + '/')
    return entry.name.endsWith('.jsonl') ? [next] : []
  })
}

const isDirectory = (file: string) => {
  try {
    return fs.statSync(file).isDirectory()
  } catch {
    return false
  }
}

/** The files of one pack folder that belong to a knowledge set, keyed by their path inside it. */
function filesOf(folder: string): Record<string, string | null> {
  const found: Record<string, string | null> = {}
  for (const root of [knowledgeFiles.atomsFolder, knowledgeFiles.sourcesFolder, knowledgeFiles.conceptsFolder])
    for (const relative of jsonlBelow(folder, root)) found[relative] = text(path.join(folder, relative)) ?? null
  return found
}

/** A folder, or a link to one. */
const isFolder = (name: string) => {
  try {
    return fs.statSync(path.join(packsRoot, name)).isDirectory()
  } catch {
    return false
  }
}

export function read(): KnowledgeSet[] {
  let folders: string[] = []
  try {
    folders = fs.readdirSync(packsRoot).filter(isFolder).sort()
  } catch {
    return []
  }
  const sets = folders.flatMap((id) => assembleKnowledge(id, filesOf(path.join(packsRoot, id))) ?? [])
  for (const set of sets) if (set.problems.length) console.warn(`knowledge ${set.id}: ${set.problems.length} lines skipped`)
  return sets
}
