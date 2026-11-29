// Reads the knowledge sets: every folder under the packs folder that holds atoms/*.jsonl (the layout of the knowledge branch,
// so the branch can be cloned into such a folder). Read only; a file that cannot be read counts as missing, a bad line is reported by the shared reader.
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

/** The files of one pack folder that belong to a knowledge set, keyed by their path inside it. */
function filesOf(folder: string): Record<string, string | null> {
  const found: Record<string, string | null> = {}
  let names: string[] = []
  try {
    names = fs.readdirSync(path.join(folder, 'atoms')).filter((name) => name.endsWith('.jsonl'))
  } catch {
    /* no atoms folder: not a knowledge set */
  }
  for (const name of names) found[knowledgeFiles.atomsFolder + name] = text(path.join(folder, 'atoms', name)) ?? null
  for (const relative of [knowledgeFiles.sources, knowledgeFiles.concepts]) {
    const content = text(path.join(folder, relative))
    if (content !== undefined) found[relative] = content
  }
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
