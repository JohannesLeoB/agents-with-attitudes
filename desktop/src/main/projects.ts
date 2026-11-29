// Reads and writes the projects the Swift app keeps as folders (FolderProjectAdapter): every subfolder of the root is a project, every subfolder
// of <root>/<leadFolder> a lead, each with an optional facts file (default projekt.json). Tasks, milestones and times come from ClickUp and
// Clockodo over the network and are not here. Only one app runs at a time, so this one may write what Swift writes.
import fs from 'node:fs'
import path from 'node:path'
import * as folderName from '../shared/folder_name'
import { appleJSON, emptyFacts, mergeFacts, readFacts, type Facts } from '../shared/project_facts'
import type { FolderRules, ProjectDraft, ProjectFileEntry, ProjectRecord, ProjectRef, ProjectRename, SchemeFolder } from '../shared/project_record'
import type { Failure, Result } from '../shared/basics'
import { bookmarkPath } from './bookmark'
import * as settings from './settings'
import { within } from './sqlite'

export type { FolderRules as Rules, ProjectDraft as Draft, ProjectRef as Ref }

const rootKey = 'projects.folder.root'
/** The folder the user chose in this app: it wins over Swift's bookmark. */
const pathKey = 'projects.folder.path'

const fail = (key: string, ...args: string[]): Failure => ({ error: { key, args } })

/** The root folder: the folder chosen in this app; when none is chosen, the path inside Swift's bookmark. `none` when neither gives a path. */
export function root(): { path?: string; source: 'bookmark' | 'setting' | 'none' } {
  const found = settings.read([rootKey, pathKey])
  const bookmark = found[rootKey]
  const resolved = typeof bookmark === 'string' ? bookmarkPath(Buffer.from(bookmark, 'base64')) : undefined
  const chosen = typeof found[pathKey] === 'string' && found[pathKey] ? (found[pathKey] as string) : undefined
  if (chosen) return { path: chosen, source: 'setting' }
  return resolved ? { path: resolved, source: 'bookmark' } : { source: 'none' }
}

/** Stores the folder the user chose as the projects folder. */
export function choose(folder: string): Result {
  return settings.write(pathKey, folder)
}

/** One folder or file name as a single path segment: not empty, no `/` or NUL (the file system cannot hold them), and not `.` or `..`. A backslash is a letter like any other. */
const segment = (value: string) => !!value.trim() && !/[/\0]/.test(value) && value.trim() !== '.' && value.trim() !== '..'

const clean = (value: string) => {
  const trimmed = value.trim()
  return segment(trimmed) ? trimmed : undefined
}

/** A refusal with its own text: a key of Resources/projects.localizable.json and its values. */
class Refusal extends Error {
  constructor(readonly key: string, readonly args: string[]) { super(key) }
}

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

/** A UTF-8 byte order mark in front of the text is not part of it. */
const withoutMark = (text: string) => (text.charCodeAt(0) === 0xfeff ? text.slice(1) : text)

/**
 * The facts file. Only a file whose content is no JSON object counts as `unreadable`: that is the one a change sets aside.
 * A file that cannot be read at all (no permission, a folder, a failing disk) has no content to judge: `failure` says why, and nothing is changed on disk.
 * A file that does not exist, or holds nothing but white space, has no facts yet.
 */
function readFile(file: string): { facts?: Record<string, unknown>; status: 'loaded' | 'unreadable'; failure?: string } {
  let text: string
  try {
    text = fs.readFileSync(file, 'utf8')
  } catch (error) {
    return (error as NodeJS.ErrnoException).code === 'ENOENT' ? { status: 'loaded' } : { status: 'loaded', failure: String((error as Error).message ?? error) }
  }
  const body = withoutMark(text)
  if (!body.trim()) return { status: 'loaded' }
  let parsed: unknown
  try { parsed = JSON.parse(body) } catch { return { status: 'unreadable' } }
  return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? { facts: parsed as Record<string, unknown>, status: 'loaded' } : { status: 'unreadable' }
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
    customer: facts.customer || parsed?.customer || '',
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
    return { projects: folderName.newestFirst(located(base, rules).map((item) => item.record)) }
  } catch {
    return { projects: [], problem: { key: 'projects.app.rootUnreadable', args: [base] } }
  }
}

/** FolderProjectAdapter.folder(of:): a lead is looked for in the lead folder first, a project in the root first. */
function folderOf(ref: ProjectRef, rules: FolderRules): string {
  const base = root().path
  if (!base) throw new Error('projects.app.noRoot')
  const leads = clean(rules.leadFolder)
  if (!segment(ref.name) || ref.name.startsWith('.')) throw new Error('projects.app.unknown')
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

/** The whole tree of a project folder, every level and the empty folders too: a folder row, then what lies in it (folders first, as Finder sorts). The facts file is left out. */
export function files(rules: FolderRules, ref: ProjectRef): { files: ProjectFileEntry[] } | Result {
  return guarded(() => {
    const folder = folderOf(ref, rules)
    const facts = clean(rules.factsFile)
    const found: ProjectFileEntry[] = []
    const walk = (directory: string, relative: string, above: string[]) => {
      let listed: Node[]
      try { listed = entries(directory) } catch (error) { if (!relative) throw error; return }
      for (const node of listed) {
        const id = relative ? relative + '/' + node.name : node.name
        if (!node.folder) {
          if (relative || node.name !== facts) found.push({ id, name: node.name, size: node.size, type: '', folder: relative, absolute: node.url })
          continue
        }
        found.push({ id, name: node.name, size: 0, type: '', folder: relative, absolute: node.url, directory: true })
        let real = node.url
        try { real = fs.realpathSync(node.url) } catch { /* shown, not entered */ }
        if (!above.includes(real)) walk(node.url, id, [...above, real])
      }
    }
    walk(folder, '', [fs.realpathSync(folder)])
    return { files: found }
  })
}

const folderPaths = (folders: SchemeFolder[], prefix = ''): string[] =>
  folders.flatMap((folder) => {
    const here = prefix ? prefix + '/' + checkSegment(folder.name) : checkSegment(folder.name)
    return [here, ...folderPaths(folder.children ?? [], here)]
  })

/** Where a facts file that cannot be read goes: next to itself, with `.unreadable` (and a number when that is taken). */
function asideName(folder: string, file: string) {
  let name = file + '.unreadable'
  for (let number = 2; fs.existsSync(path.join(folder, name)); number++) name = `${file}.unreadable ${number}`
  return name
}

/** FolderProjectAdapter.store: lays what changed between `old` and `next` over the stored facts, atomically, and keeps the folder's date.
 * A file whose content is no JSON is moved aside first and the change is written as a new file; the aside name is returned.
 * A file that cannot be read is left as it is and the change fails with the reason. */
function store(folder: string, file: string, old: Facts, next: Facts): string | undefined {
  const target = path.join(folder, file)
  const read = readFile(target)
  if (read.failure) throw new Error(read.failure)
  const { merged, changed } = mergeFacts(read.facts ?? {}, old, next)
  if (!changed) return undefined
  const dated = fs.statSync(folder)
  const aside = read.status === 'unreadable' ? asideName(folder, file) : undefined
  if (aside) fs.renameSync(target, path.join(folder, aside))
  try {
    const temporary = path.join(folder, '.' + file + '.saving')
    fs.writeFileSync(temporary, appleJSON(merged))
    fs.renameSync(temporary, target)
  } catch (error) {
    if (aside) fs.renameSync(path.join(folder, aside), target)
    throw error
  }
  fs.utimesSync(folder, dated.atime, dated.mtime)
  return aside
}

/** Writes the facts of one project: the change from `old` (what was read) to `next`. `aside` names the file that could not be read and was moved aside. */
export function write(rules: FolderRules, ref: ProjectRef, old: Facts, next: Facts): Result & { aside?: string } {
  return guarded(() => {
    const file = clean(rules.factsFile)
    if (!file) throw new Error('projects.app.noFactsFile')
    const aside = store(folderOf(ref, rules), file, readFacts(old), readFacts(next))
    return aside ? { aside } : {}
  })
}

/** Renames the project's folder on disk: to `name`, or with the year and serial of `number` (2026-014) put where the old ones stand. The facts file stays as it is. */
export function rename(rules: FolderRules, ref: ProjectRef, change: ProjectRename): { record: ProjectRecord } | Result {
  return guarded(() => {
    const folder = folderOf(ref, rules)
    const before = record({ name: ref.name, url: folder, folder: true, size: 0, modified: 0 }, ref.lead, rules)
    let name = ref.name
    if (change.name !== undefined) name = checkSegment(change.name)
    else if (change.number !== undefined) {
      const typed = /^\s*(\d{4})\D+(\d+)\s*$/.exec(change.number)
      if (!typed) throw new Refusal('projects.error.number', [change.number])
      const [year, serial] = [Number(typed[1]), Number(typed[2])]
      const here = folderName.read(ref.name, rules.rootPattern)
      name = checkSegment(folderName.renumber(ref.name, rules.rootPattern, year, serial)
        ?? (folderName.numbered(rules.rootPattern) ? folderName.name(rules.rootPattern, year, serial, here?.customer ?? '', here?.code ?? '') : (() => { throw new Error('projects.app.noPattern') })()))
    }
    const target = path.join(path.dirname(folder), name)
    if (target !== folder) {
      // Finder lets a name change only in its capitals; the file system then reports the target as taken.
      if (fs.existsSync(target) && target.toLowerCase() !== folder.toLowerCase()) throw new Error('projects.app.exists')
      fs.renameSync(folder, target)
    }
    const renamed = record({ name, url: target, folder: true, size: 0, modified: fs.statSync(target).mtimeMs }, ref.lead, rules)
    if (renamed.id !== before.id) pointAt(rules, before.id, renamed.id, target)
    return { record: renamed }
  })
}

/** Every other project whose facts say it is an addendum to `from` now says `to`. */
function pointAt(rules: FolderRules, from: string, to: string, except: string) {
  const file = clean(rules.factsFile)
  const base = root().path
  if (!file || !base) return
  for (const item of located(base, rules)) {
    if (item.url === except || item.record.facts.supplementTo !== from) continue
    store(item.url, file, item.record.facts, { ...item.record.facts, supplementTo: to })
  }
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

/** A path inside a project folder as segments, each one name; "" is the folder itself. */
function inside(folder: string, relative: string) {
  const parts = relative.split('/').filter(Boolean).map(checkSegment)
  const target = path.join(folder, ...parts)
  if (!within(folder, target)) throw new Error('outside the projects folder')
  return { parts, target }
}

/** A name that is free in the folder: a number is added before the ending when the name is taken (FileName.unique). */
function freeName(folder: string, name: string) {
  const ending = path.extname(name)
  const stem = name.slice(0, name.length - ending.length)
  let free = name
  for (let number = 2; fs.existsSync(path.join(folder, free)); number++) free = `${stem} ${number}${ending}`
  return free
}

/** FolderProjectAdapter.place: copies the files into a folder of the project (made when it is not there yet); "" is the project folder. Returns the project's files. */
export function addFiles(rules: FolderRules, ref: ProjectRef, relative: string, added: { name: string; bytes: Uint8Array }[]): { files: ProjectFileEntry[] } | Result {
  return guarded(() => {
    const { target } = inside(folderOf(ref, rules), relative)
    fs.mkdirSync(target, { recursive: true })
    for (const file of added) fs.writeFileSync(path.join(target, freeName(target, checkSegment(file.name))), file.bytes, { flag: 'wx' })
    return files(rules, ref) as { files: ProjectFileEntry[] }
  })
}

const asideRoot = '.aside'

/** Moves a file of the project aside (into `.aside/<stamp>/` below the project folder, with its path); `aside` names the stamp that brings it back. */
export function removeFile(rules: FolderRules, ref: ProjectRef, id: string): { aside: string } | Result {
  return guarded(() => {
    const folder = folderOf(ref, rules)
    const { parts, target } = inside(folder, id)
    if (!parts.length || isFolder(target) || !fs.existsSync(target)) throw new Error('projects.app.unknown')
    if (parts.length === 1 && parts[0] === clean(rules.factsFile)) throw new Error('projects.app.unknown')
    const base = new Date().toISOString().replace(/[:.]/g, '-')
    fs.mkdirSync(path.join(folder, asideRoot), { recursive: true })
    let stamp = base
    for (let number = 2; ; number++) {
      try { fs.mkdirSync(path.join(folder, asideRoot, stamp)); break } catch (error) { if ((error as NodeJS.ErrnoException).code !== 'EEXIST') throw error; stamp = `${base}_${number}` }
    }
    const aside = path.join(folder, asideRoot, stamp, ...parts)
    fs.mkdirSync(path.dirname(aside), { recursive: true })
    fs.renameSync(target, aside)
    return { aside: stamp }
  })
}

/** Brings a file moved aside back to where it was; when that name is taken now, it gets a number. */
export function restoreFile(rules: FolderRules, ref: ProjectRef, aside: string, id: string): Result {
  return guarded(() => {
    const folder = folderOf(ref, rules)
    const { parts, target } = inside(folder, id)
    const stamp = checkSegment(aside)
    const from = path.join(folder, asideRoot, stamp, ...parts)
    if (!fs.existsSync(from)) throw new Error('projects.app.unknown')
    fs.mkdirSync(path.dirname(target), { recursive: true })
    fs.renameSync(from, path.join(path.dirname(target), freeName(path.dirname(target), path.basename(target))))
    // The stamp folder goes when nothing else lies in it; a folder with other files stays.
    const top = path.join(folder, asideRoot, stamp)
    for (let at = path.dirname(from); at.startsWith(top); at = path.dirname(at)) {
      try { fs.rmdirSync(at) } catch { break }
    }
    return {}
  })
}

/** FolderProjectAdapter.add(folder:): makes the folder (and those above it) in the project. `made` is the topmost folder that was new, for taking it back. */
export function addFolder(rules: FolderRules, ref: ProjectRef, relative: string): { made: string } | Result {
  return guarded(() => {
    const folder = folderOf(ref, rules)
    const { parts, target } = inside(folder, relative)
    if (!parts.length) throw new Refusal('projects.error.folderName', [relative])
    const first = parts.findIndex((_, at) => !fs.existsSync(path.join(folder, ...parts.slice(0, at + 1))))
    fs.mkdirSync(target, { recursive: true })
    return { made: first < 0 ? '' : parts.slice(0, first + 1).join('/') }
  })
}

/** Whether a folder holds no file at any depth (only folders, which may be empty). */
const hollow = (folder: string): boolean => fs.readdirSync(folder, { withFileTypes: true }).every((entry) => entry.isDirectory() && hollow(path.join(folder, entry.name)))

/** Takes back a folder that was made: only when no file lies in it or below it. */
export function removeFolder(rules: FolderRules, ref: ProjectRef, relative: string): Result {
  return guarded(() => {
    const { parts, target } = inside(folderOf(ref, rules), relative)
    if (!parts.length) throw new Error('projects.app.unknown')
    if (!hollow(target)) throw new Refusal('projects.app.notEmpty', [])
    fs.rmSync(target, { recursive: true })
    return {}
  })
}

/** FolderProjectAdapter.promote: a lead becomes a numbered project: it leaves the lead folder under the next serial of `year`, and the scheme's folders are laid in it. */
export function promote(rules: FolderRules, ref: ProjectRef, year: number): { record: ProjectRecord } | Result {
  return guarded(() => {
    const base = root().path
    if (!base) throw new Error('projects.app.noRoot')
    const source = folderOf(ref, rules)
    const lead = record({ name: ref.name, url: source, folder: true, size: 0, modified: 0 }, true, rules)
    if (lead.factsStatus !== 'loaded') throw new Refusal('projects.failure.factsUnreadable', [])
    if (!folderName.numbered(rules.rootPattern)) throw new Error('projects.app.noPattern')
    if (!Number.isInteger(year) || year < 1000 || year > 9999) throw new Refusal('projects.error.year', [String(year)])
    const serial = folderName.nextSerial(year, located(base, rules).map((item) => item.record))
    const name = checkSegment(folderName.name(rules.rootPattern, year, serial, lead.customer, lead.code))
    const target = path.join(base, name)
    if (fs.existsSync(target)) throw new Error('projects.app.exists')
    const file = clean(rules.factsFile)
    if (file) store(source, file, lead.facts, { ...lead.facts, lead: false })
    fs.renameSync(source, target)
    for (const here of folderPaths(rules.folders)) fs.mkdirSync(path.join(target, here), { recursive: true })
    return { record: record({ name, url: target, folder: true, size: 0, modified: fs.statSync(target).mtimeMs }, false, rules) }
  })
}

/** Takes a promotion back: the project returns to the lead folder under its old name and is a lead again. The folders the scheme laid in it stay. */
export function demote(rules: FolderRules, ref: ProjectRef, leadName: string): { record: ProjectRecord } | Result {
  return guarded(() => {
    const base = root().path
    const leads = clean(rules.leadFolder)
    if (!base || !leads) throw new Error('projects.app.noLeadFolder')
    const source = folderOf(ref, rules)
    const here = record({ name: ref.name, url: source, folder: true, size: 0, modified: 0 }, false, rules)
    const target = path.join(base, leads, checkSegment(leadName))
    if (fs.existsSync(target)) throw new Error('projects.app.exists')
    const file = clean(rules.factsFile)
    if (file) store(source, file, here.facts, { ...here.facts, lead: true })
    fs.mkdirSync(path.join(base, leads), { recursive: true })
    fs.renameSync(source, target)
    return { record: record({ name: path.basename(target), url: target, folder: true, size: 0, modified: fs.statSync(target).mtimeMs }, true, rules) }
  })
}
