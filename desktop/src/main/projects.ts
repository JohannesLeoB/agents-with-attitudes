// Reads and writes the projects the Swift app keeps as folders (FolderProjectAdapter): every subfolder of the root is a project, every subfolder
// of <root>/<leadFolder> a lead, each with an optional facts file (default projekt.json). Tasks, milestones and times come from ClickUp and
// Clockodo over the network and are not here. Only one app runs at a time, so this one may write what Swift writes.
import fs from 'node:fs'
import path from 'node:path'
import * as folderName from '../shared/folder_name'
import { appleJSON, emptyFacts, mergeFacts, readFacts, type Facts } from '../shared/project_facts'
import type { FolderRules, ProjectDraft, ProjectFileEntry, ProjectRecord, ProjectRef, SchemeFolder } from '../shared/project_record'
import type { Failure, Result } from '../shared/result'
import { bookmarkPath } from './bookmark'
import * as settings from './settings'

export type { FolderRules as Rules, ProjectDraft as Draft, ProjectRef as Ref }

const rootKey = 'projects.folder.root'

const fail = (key: string, ...args: string[]): Failure => ({ error: { key, args } })

/** The root folder: the path inside Swift's bookmark. `none` when there is no bookmark or it gives no path. */
export function root(): { path?: string; source: 'bookmark' | 'none' } {
  const bookmark = settings.read([rootKey])[rootKey]
  const resolved = typeof bookmark === 'string' ? bookmarkPath(Buffer.from(bookmark, 'base64')) : undefined
  return resolved ? { path: resolved, source: 'bookmark' } : { source: 'none' }
}

/** One folder or file name as a single path segment: not empty, no separator or NUL, and not `.` or `..`. */
const segment = (value: string) => !!value.trim() && !/[/\\\0]/.test(value) && value.trim() !== '.' && value.trim() !== '..'

const clean = (value: string) => {
  const trimmed = value.trim()
  return segment(trimmed) ? trimmed : undefined
}

/** A refusal with its own text: a key of Resources/projects.localizable.json and its values. */
class Refusal extends Error {
  constructor(readonly key: string, readonly args: string[]) { super(key) }
}

const within = (base: string, target: string) => target === base || target.startsWith(base + path.sep)

/** Refuses a name that is not one segment (checked in the main process: the renderer's rules are only what it was told). */
function checkSegment(value: string) {
  if (!segment(value)) throw new Refusal('projects.error.folderName', [value])
  return value.trim()
}

type Node = { name: string; url: string; folder: boolean; size: number; modified: number }

const packages = new Set(['.app', '.bundle', '.framework', '.pages', '.numbers', '.key', '.rtfd', '.xcodeproj', '.photoslibrary'])
const collator = new Intl.Collator(undefined, { numeric: true, sensitivity: 'base' })

/** FolderProjectAdapter.entries: visible entries, folders first, then by name as Finder sorts. A package is a file. */
function entries(folder: string): Node[] {
  return fs.readdirSync(folder, { withFileTypes: true })
    .filter((entry) => !entry.name.startsWith('.'))
    .map((entry) => {
      const url = path.join(folder, entry.name)
      let stat: fs.Stats | undefined
      try { stat = fs.statSync(url) } catch { /* a broken link reads as an empty file */ }
      const directory = !!stat?.isDirectory() && !packages.has(path.extname(entry.name).toLowerCase())
      return { name: entry.name, url, folder: directory, size: directory ? 0 : stat?.size ?? 0, modified: stat?.mtimeMs ?? 0 }
    })
    .sort((left, right) => (left.folder === right.folder ? collator.compare(left.name, right.name) : left.folder ? -1 : 1))
}

const isFolder = (url: string) => { try { return fs.statSync(url).isDirectory() } catch { return false } }

function readFile(file: string): { facts?: Record<string, unknown>; status: 'loaded' | 'unreadable' } {
  if (!fs.existsSync(file)) return { status: 'loaded' }
  try {
    const parsed: unknown = JSON.parse(fs.readFileSync(file, 'utf8'))
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? { facts: parsed as Record<string, unknown>, status: 'loaded' } : { status: 'unreadable' }
  } catch {
    return { status: 'unreadable' }
  }
}

function record(node: Node, lead: boolean, rules: FolderRules): ProjectRecord {
  const file = clean(rules.factsFile)
  const read = file ? readFile(path.join(node.url, file)) : { status: 'loaded' as const }
  const facts = readFacts(read.facts)
  facts.lead = facts.lead || lead
  const parsed = lead ? undefined : folderName.read(node.name, rules.rootPattern)
  const numbered = parsed?.year !== undefined && parsed.serial !== undefined
  const leads = clean(rules.leadFolder) ?? ''
  return {
    id: numbered ? folderName.id(parsed.year!, parsed.serial!) : lead ? leads + '/' + node.name : node.name,
    name: node.name,
    lead,
    year: numbered ? parsed.year : undefined,
    serial: numbered ? parsed.serial : undefined,
    customer: parsed?.customer || facts.customer,
    code: parsed?.code || facts.code,
    modified: node.modified,
    facts,
    factsStatus: read.status,
  }
}

type Located = { record: ProjectRecord; url: string }

/** FolderProjectAdapter.located: the projects, then the leads; an id that two folders share becomes the folder name. */
function located(base: string, rules: FolderRules): Located[] {
  const leads = clean(rules.leadFolder)
  const found: Located[] = entries(base).filter((node) => node.folder && node.name !== leads)
    .map((node) => ({ record: record(node, false, rules), url: node.url }))
  const leadsURL = leads ? path.join(base, leads) : undefined
  if (leadsURL && isFolder(leadsURL)) {
    found.push(...entries(leadsURL).filter((node) => node.folder).map((node) => ({ record: record(node, true, rules), url: node.url })))
  }
  const count = new Map<string, number>()
  for (const { record: item } of found) count.set(item.id, (count.get(item.id) ?? 0) + 1)
  return found.map((item) => (count.get(item.record.id)! > 1 ? { ...item, record: { ...item.record, id: item.record.name } } : item))
}

/** The projects and leads of the root. `problem` says why there are none: no root set, or the root cannot be read. */
export function list(rules: FolderRules): { projects: ProjectRecord[]; problem?: { key: string; args: string[] } } {
  const base = root().path
  if (!base) return { projects: [], problem: { key: 'projects.app.noRoot', args: [] } }
  try {
    return { projects: located(base, rules).map((item) => item.record) }
  } catch {
    return { projects: [], problem: { key: 'projects.app.rootUnreadable', args: [base] } }
  }
}

/** FolderProjectAdapter.folder(of:): a lead is looked for in the lead folder first, a project in the root first. */
function folderOf(ref: ProjectRef, rules: FolderRules): string {
  const base = root().path
  if (!base) throw new Error('projects.app.noRoot')
  const leads = clean(rules.leadFolder)
  if (!ref.name || ref.name.includes('/') || ref.name.startsWith('.')) throw new Error('projects.app.unknown')
  const bases = ref.lead ? [leads && path.join(base, leads), base] : [base, leads && path.join(base, leads)]
  const direct = bases.flatMap((candidate) => (candidate ? [path.join(candidate, ref.name)] : [])).find(isFolder)
  if (!direct) throw new Error('projects.app.unknown')
  return direct
}

const guarded = <T extends object>(work: () => T): T | Result => {
  try {
    return work()
  } catch (error) {
    if (error instanceof Refusal) return fail(error.key, ...error.args)
    const message = String((error as Error).message ?? error)
    return message.startsWith('projects.app.') ? fail(message) : fail('projects.app.writeFailed', message)
  }
}

/** The files of a project folder: its top level, and the files one level down in each of its folders. The facts file is left out. */
export function files(rules: FolderRules, ref: ProjectRef): { files: ProjectFileEntry[] } | Result {
  return guarded(() => {
    const folder = folderOf(ref, rules)
    const facts = clean(rules.factsFile)
    const entry = (node: Node, group: string, relative: string): ProjectFileEntry =>
      ({ id: relative, name: node.name, size: node.size, type: '', folder: group, absolute: node.url })
    const found: ProjectFileEntry[] = []
    for (const node of entries(folder)) {
      if (!node.folder) {
        if (node.name !== facts) found.push(entry(node, '', node.name))
        continue
      }
      for (const inner of entries(node.url)) if (!inner.folder) found.push(entry(inner, node.name, node.name + '/' + inner.name))
    }
    return { files: found }
  })
}

const folderPaths = (folders: SchemeFolder[], prefix = ''): string[] =>
  folders.flatMap((folder) => {
    const here = prefix ? prefix + '/' + checkSegment(folder.name) : checkSegment(folder.name)
    return [here, ...folderPaths(folder.children ?? [], here)]
  })

/** FolderProjectAdapter.store: lays what changed between `old` and `next` over the stored facts, atomically, and keeps the folder's date. */
function store(folder: string, file: string, old: Facts, next: Facts) {
  const target = path.join(folder, file)
  const read = readFile(target)
  if (read.status !== 'loaded') throw new Error('projects.app.factsUnreadable')
  const { merged, changed } = mergeFacts(read.facts ?? {}, old, next)
  if (!changed) return
  const dated = fs.statSync(folder)
  const temporary = path.join(folder, '.' + file + '.saving')
  fs.writeFileSync(temporary, appleJSON(merged))
  fs.renameSync(temporary, target)
  fs.utimesSync(folder, dated.atime, dated.mtime)
}

/** Writes the facts of one project: the change from `old` (what was read) to `next`. A project whose facts file cannot be read is never written. */
export function write(rules: FolderRules, ref: ProjectRef, old: Facts, next: Facts): Result {
  return guarded(() => {
    const file = clean(rules.factsFile)
    if (!file) throw new Error('projects.app.noFactsFile')
    store(folderOf(ref, rules), file, readFacts(old), readFacts(next))
    return {}
  })
}

/** FolderProjectAdapter.create: a lead is a folder in the lead folder; a project gets the next serial of its year, the scheme's folders and its facts. */
export function create(rules: FolderRules, draft: ProjectDraft): { record: ProjectRecord } | Result {
  return guarded(() => {
    const base = root().path
    if (!base) throw new Error('projects.app.noRoot')
    const lead = draft.start === 'lead'
    const facts = readFacts(draft.facts)
    let name: string
    let parent = base
    if (lead) {
      if (!rules.leadFolder.trim()) throw new Error('projects.app.noLeadFolder')
      parent = path.join(base, checkSegment(rules.leadFolder))
      name = checkSegment([facts.customer, facts.title].map(folderName.safeName).filter(Boolean).join(' '))
    } else {
      if (!folderName.numbered(rules.rootPattern)) throw new Error('projects.app.noPattern')
      if (!Number.isInteger(draft.year) || draft.year < 1000 || draft.year > 9999) throw new Refusal('projects.error.year', [String(draft.year)])
      const serial = folderName.nextSerial(draft.year, located(base, rules).map((item) => item.record))
      name = checkSegment(folderName.name(rules.rootPattern, draft.year, serial, facts.customer, facts.code))
    }
    const folder = path.join(parent, name)
    const inner = lead ? [] : folderPaths(rules.folders).map((here) => path.join(folder, here))
    if (!within(parent, folder) || !within(base, parent) || folder === base || inner.some((target) => !within(folder, target))) throw new Error('outside the projects folder')
    if (fs.existsSync(folder)) throw new Error('projects.app.exists')
    fs.mkdirSync(folder, { recursive: lead })
    for (const target of inner) fs.mkdirSync(target, { recursive: true })
    const file = clean(rules.factsFile)
    if (file) store(folder, file, emptyFacts(), facts)
    return { record: record({ name: path.basename(folder), url: folder, folder: true, size: 0, modified: fs.statSync(folder).mtimeMs }, lead, rules) }
  })
}
