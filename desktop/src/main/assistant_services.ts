// What the assistant keeps and what it reaches: its conversations and files on disk, its keys (the Claude API key, the GitHub token, the token of each MCP server, kept the way
// every connection keeps its values), GitHub over REST and the files an answer is rendered into (PDF, PNG). The Swift app's conversations are not read.
import { app, BrowserWindow, safeStorage, session } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import { pathToFileURL } from 'node:url'
import type { Block, Conversation, ConversationSummary, DiffFile, KeyKind, KeyState, Turn } from '../shared/assistant_record'
import type { Result } from '../shared/basics'
import { markdownToHtml } from '../shared/markdown'
import { keychainHeld } from './connectors/registry'
import * as secrets from './connectors/registry'
import { hasTable, open, support, text, within } from './sqlite'

// ======== Conversations and files on disk ========

// What the assistant keeps on disk, in the app's own folder: one JSON file per conversation (the blocks the screen shows and, per turn, the messages
// the model saw), the files an answer made, and the files the user attached. The Swift app keeps its conversations in its own Codable format with its own
// block kinds; the desktop assistant does not read them, and its files carry the version of the format so that a later reader can.

const root = path.join(support, 'Assistant')
const conversations = path.join(root, 'Conversations')
const answers = path.join(root, 'Files')
const attachments = path.join(root, 'Attachments')

/** A conversation as stored: the screen's part, and the model's part of each turn (what came after the user's message). */
export type Stored = Conversation & { version: 1; wire: Record<string, unknown[]>; /** The server compacts this conversation's earlier turns: switched on when it grew past the model's window. */ compact?: boolean }

const fileOf = (id: string) => path.join(conversations, id.replace(/[^\w-]/g, '') + '.json')

/** One object per conversation while it is in use: a running turn, a rename, a pin, an undo and a second question all change this one object, so none of them writes over another's change.
 * It is dropped when nothing runs in the conversation any more (`release`). */
const inUse = new Map<string, Stored>()

const parse = (id: string): Stored | undefined => {
  try { return JSON.parse(fs.readFileSync(fileOf(id), 'utf8')) as Stored } catch { return undefined }
}

/** The conversation, from memory when it is in use, else from disk. A turn that was running when the app closed did not finish: it is settled as interrupted and its open cards as declined.
 * A turn that is running now is never touched (a conversation in memory is the live one). */
export function getConversation(id: string): Stored | undefined {
  const have = inUse.get(id)
  if (have) return have
  const stored = parse(id)
  if (!stored) return undefined
  for (const turn of stored.turns)
    if (turn.status === 'running') {
      turn.status = 'failed'
      turn.blocks = turn.blocks.map((block) => (block.type === 'card' && block.state === 'pending' ? { ...block, state: 'declined' as const } : block.type === 'thinking' ? { ...block, live: false } : block))
    }
  inUse.set(id, stored)
  return stored
}

/** Lets go of the in-memory object when nothing is running in it. */
export const releaseConversation = (id: string) => void inUse.delete(id)

export function writeConversation(stored: Stored) {
  fs.mkdirSync(conversations, { recursive: true })
  const file = fileOf(stored.id)
  const temporary = file + '.saving'
  fs.writeFileSync(temporary, JSON.stringify(stored))
  fs.renameSync(temporary, file)
}

export function createConversation(id: string, title: string, area: string, now: number): Stored {
  const made: Stored = { version: 1, id, title, created: now, updated: now, pinned: false, area, mentions: [], turns: [], wire: {}, compact: false }
  inUse.set(id, made)
  return made
}

const previewOf = (turns: Turn[]) => {
  const last = [...turns].reverse().find((turn) => turn.blocks.some((block) => block.type === 'text'))
  const block = last?.blocks.filter((entry) => entry.type === 'text').at(-1)
  return block && block.type === 'text' ? block.text.replace(/[*_`#>|]|-{2,}/g, '').replace(/\s+/g, ' ').trim().slice(0, 140) : ''
}

export function listConversations(running: (id: string) => boolean): ConversationSummary[] {
  if (!fs.existsSync(conversations)) return []
  const found: ConversationSummary[] = []
  for (const name of fs.readdirSync(conversations).filter((entry) => entry.endsWith('.json'))) {
    const id = name.slice(0, -5)
    const stored = inUse.get(id) ?? parse(id)
    if (stored) found.push({ id: stored.id, title: stored.title, created: stored.created, updated: stored.updated, pinned: stored.pinned, area: stored.area, preview: previewOf(stored.turns), turns: stored.turns.length, running: running(stored.id) })
  }
  return found.sort((a, b) => Number(b.pinned) - Number(a.pinned) || b.updated - a.updated)
}

/** Without the model's part: what the renderer needs. */
export function viewConversation(id: string): Conversation | undefined {
  const stored = getConversation(id)
  if (!stored) return undefined
  const { version: _version, wire: _wire, compact: _compact, ...shown } = stored
  return structuredClone(shown)
}

export function changeConversation(id: string, edit: { title?: string; pinned?: boolean }) {
  const stored = getConversation(id)
  if (!stored) return
  if (edit.title !== undefined && edit.title.trim()) stored.title = edit.title.trim()
  if (edit.pinned !== undefined) stored.pinned = edit.pinned
  writeConversation(stored)
}

/** A conversation goes aside, never away: its file moves into the folder of deleted ones. */
export function removeConversation(id: string) {
  inUse.delete(id)
  const file = fileOf(id)
  if (!fs.existsSync(file)) return
  const aside = path.join(root, 'Deleted')
  fs.mkdirSync(aside, { recursive: true })
  fs.renameSync(file, path.join(aside, path.basename(file)))
}

const free = (folder: string, wanted: string) => {
  const ending = path.extname(wanted)
  const stem = wanted.slice(0, wanted.length - ending.length)
  let target = path.join(folder, wanted)
  for (let number = 2; fs.existsSync(target); number++) target = path.join(folder, `${stem} ${number}${ending}`)
  return target
}

const cleanName = (name: string) => path.basename(name).replace(/[\0/\\]/g, '_') || 'file'

/** Writes a file an answer made, under a free name; returns where it is. */
export function answerFile(conversation: string, name: string, bytes: Uint8Array | string): string {
  const folder = path.join(answers, conversation.replace(/[^\w-]/g, ''))
  fs.mkdirSync(folder, { recursive: true })
  const target = free(folder, cleanName(name))
  fs.writeFileSync(target, bytes)
  return target
}

/** Keeps a file the user attached; returns where it is. */
export function attachFile(conversation: string, id: string, name: string, bytes: Uint8Array): string {
  const folder = path.join(attachments, conversation.replace(/[^\w-]/g, ''), id.replace(/[^\w-]/g, ''))
  fs.mkdirSync(folder, { recursive: true })
  const target = path.join(folder, cleanName(name))
  fs.writeFileSync(target, bytes)
  return target
}

export const attachedFile = (conversation: string, id: string, name: string) =>
  path.join(attachments, conversation.replace(/[^\w-]/g, ''), id.replace(/[^\w-]/g, ''), cleanName(name))

/** Whether a path lies in what the assistant keeps (answers and attachments), after `..` and links are resolved. */
export function keptFile(file: string): boolean {
  try {
    const real = fs.realpathSync(file)
    return [answers, attachments].some((folder) => fs.existsSync(folder) && within(fs.realpathSync(folder), real))
  } catch {
    return false
  }
}

// ======== Keys ========

// The keys of the assistant: the Claude API key, the GitHub token and the token of each MCP server. They are kept the way every connection keeps its values: in the one
// encrypted store of the connections (connectors/registry.ts), under the connection id `assistant`; the Swift app's Keychain item is read through the one Keychain reader
// (connectors/registry.ts). Nothing is written in plain text. The renderer learns only where a key is kept, never the key.

const connection = 'assistant'
/** Where the first version kept the keys: one file of encrypted entries. Read once, moved into the store, removed. */
const earlier = path.join(support, 'Assistant', 'keys.json')

const protectedHere = () => {
  try { return safeStorage.isEncryptionAvailable() } catch { return false }
}

function moveEarlier() {
  if (!fs.existsSync(earlier) || !protectedHere()) return
  try {
    const old = JSON.parse(fs.readFileSync(earlier, 'utf8')) as Record<string, string>
    const next = { ...(secrets.read(connection) ?? {}) }
    for (const [kind, sealed] of Object.entries(old)) next[kind] ??= safeStorage.decryptString(Buffer.from(sealed, 'base64'))
    secrets.write(connection, next)
    fs.rmSync(earlier)
  } catch { /* what cannot be moved stays where it is */ }
}

const keptKeys = (): Record<string, string> => {
  moveEarlier()
  try { return secrets.read(connection) ?? {} } catch { return {} }
}

/** The connector the Swift app made for Claude: its id names the Keychain service. */
function claudeConnector(): string | undefined {
  const db = open(path.join(support, 'alfa.sqlite'))
  if (!db) return undefined
  try {
    if (!hasTable(db, 'inlet')) return undefined
    for (const row of db.prepare('select id, json from inlet').all() as { id: string; json: unknown }[]) {
      try { if (JSON.parse(text(row.json)).provider === 'claude') return row.id } catch { /* a row that is no JSON is no connector */ }
    }
  } finally {
    db.close()
  }
  return undefined
}

async function fromKeychain(): Promise<string | undefined> {
  const id = claudeConnector()
  return id ? (await keychainHeld(id, ['key'])).key : undefined
}

/** The key, or undefined when none is kept. The Claude key is looked for in the app's own store, then the Swift app's Keychain item, then ANTHROPIC_API_KEY. */
export async function readKey(kind: KeyKind): Promise<string | undefined> {
  const own = keptKeys()[kind]
  if (own || kind !== 'claude') return own
  return (await fromKeychain()) ?? (process.env.ANTHROPIC_API_KEY || undefined)
}

export async function keyState(): Promise<KeyState> {
  const own = keptKeys()
  const claude: KeyState['claude'] = own.claude ? 'app' : (await fromKeychain()) ? 'keychain' : process.env.ANTHROPIC_API_KEY ? 'environment' : 'none'
  const mcp = Object.fromEntries(Object.keys(own).filter((name) => name.startsWith('mcp:')).map((name) => [name.slice(4), true]))
  return { claude, github: own.github ? 'app' : 'none', mcp, protected: protectedHere() }
}

/** Keeps a key encrypted; an empty value forgets it. Without the system's encryption nothing is written. */
export function setKey(kind: KeyKind, value: string): Result {
  try {
    const next = { ...keptKeys() }
    if (value.trim()) {
      if (!protectedHere()) return { error: { key: 'assistant.keys.unprotected', args: [] } }
      next[kind] = value.trim()
    } else delete next[kind]
    secrets.write(connection, next)
    return {}
  } catch (error) {
    return { error: { key: 'settings.app.writeFailed', args: [String((error as Error).message ?? error)] } }
  }
}

// ======== GitHub ========

// GitHub for the assistant, over the REST API with the user's token. Reads are free; what writes (an issue, a comment, a branch with one commit
// and its pull request) is called only after the user confirmed a card. A change of code never touches the default branch: it goes to a new branch
// as one commit and is opened as a pull request. `fetch` is the global one at call time, so a check can replace it.

const api = 'https://api.github.com'

export class GitHubError extends Error {
  constructor(readonly status: number, message: string) {
    super(message)
  }
}

type Json = Record<string, any>

export async function githubCall(token: string, method: string, route: string, body?: unknown): Promise<any> {
  const response = await fetch(route.startsWith('http') ? route : api + route, {
    method,
    headers: {
      accept: 'application/vnd.github+json',
      authorization: `Bearer ${token}`,
      'x-github-api-version': '2022-11-28',
      'user-agent': 'alfa_os',
      ...(body ? { 'content-type': 'application/json' } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  })
  const text = await response.text()
  let data: unknown
  try { data = text ? JSON.parse(text) : undefined } catch { data = text }
  if (!response.ok) throw new GitHubError(response.status, (data as Json | undefined)?.message ?? `HTTP ${response.status}`)
  return data
}

/** Whether a path stays inside the repository: no `..` or `.` segment, no empty one, no backslash or NUL, not absolute. */
export const insideRepository = (file: string) => !!file && !file.startsWith('/') && !/[\\\0]/.test(file) && file.split('/').every((part) => part !== '' && part !== '.' && part !== '..' && part.toLowerCase() !== '.git')

/** The words of a search without any qualifier that names another place: the repository of the call is the only one searched. */
export const plainQuery = (query: string) => query.replace(/(^|\s)-?(repo|org|user|owner|repository|path|in):\S*/gi, ' ').replace(/\s+/g, ' ').trim()

/** "owner/name", also from a full GitHub address. */
export function repoOf(value: string): string {
  const match = /^(?:https?:\/\/github\.com\/)?([\w.-]+\/[\w.-]+?)(?:\.git)?\/?$/.exec(value.trim())
  if (!match) throw new GitHubError(0, `not a repository: ${value}`)
  return match[1]
}

const user = (data: Json | null | undefined) => (data?.user?.login as string | undefined) ?? ''

export function issueBlock(repo: string, data: Json, id: string): Extract<Block, { type: 'issue' }> {
  return {
    type: 'issue', id, repo, number: data.number, title: data.title, state: data.state === 'closed' ? 'closed' : 'open', author: user(data),
    labels: (data.labels ?? []).map((label: Json | string) => (typeof label === 'string' ? label : label.name)), body: data.body ?? '', url: data.html_url, comments: data.comments,
  }
}

export async function listIssues(token: string, repo: string, options: { state?: string; labels?: string; query?: string; page?: number }): Promise<Json[]> {
  const state = options.state ?? 'open'
  if (options.query) {
    const q = `${plainQuery(options.query)} repo:${repo} is:issue${state === 'all' ? '' : ` is:${state}`}`
    const found = await githubCall(token, 'GET', `/search/issues?q=${encodeURIComponent(q)}&per_page=30&page=${options.page ?? 1}`)
    return found.items
  }
  const labels = options.labels ? `&labels=${encodeURIComponent(options.labels)}` : ''
  const all = await githubCall(token, 'GET', `/repos/${repo}/issues?state=${state}${labels}&per_page=30&page=${options.page ?? 1}`)
  return all.filter((entry: Json) => !entry.pull_request)
}

export async function readIssue(token: string, repo: string, number: number) {
  const issue = await githubCall(token, 'GET', `/repos/${repo}/issues/${number}`)
  const comments = issue.comments ? await githubCall(token, 'GET', `/repos/${repo}/issues/${number}/comments?per_page=100`) : []
  return { issue, comments: comments as Json[] }
}

export async function searchCode(token: string, repo: string, query: string): Promise<{ path: string; url: string; fragments: string[] }[]> {
  const found = await githubCall(token, 'GET', `/search/code?q=${encodeURIComponent(`${plainQuery(query)} repo:${repo}`)}&per_page=30`)
  return found.items.map((item: Json) => ({ path: item.path, url: item.html_url, fragments: (item.text_matches ?? []).map((match: Json) => match.fragment) }))
}

/** A file's text at a ref (the default branch without one); a directory lists its entries. */
export async function readRepositoryFile(token: string, repo: string, file: string, ref?: string): Promise<{ text?: string; entries?: string[]; sha: string; url: string }> {
  if (!insideRepository(file)) throw new GitHubError(0, `not a path inside the repository: ${file}`)
  const data = await githubCall(token, 'GET', `/repos/${repo}/contents/${file.split('/').map(encodeURIComponent).join('/')}${ref ? `?ref=${encodeURIComponent(ref)}` : ''}`)
  if (Array.isArray(data)) return { entries: data.map((entry: Json) => entry.path + (entry.type === 'dir' ? '/' : '')), sha: '', url: '' }
  if (data.encoding === 'base64') return { text: Buffer.from(data.content, 'base64').toString('utf8'), sha: data.sha, url: data.html_url }
  // A large file comes without its content: the raw address has it.
  const raw = await fetch(data.download_url)
  return { text: await raw.text(), sha: data.sha, url: data.html_url }
}

export async function listCommits(token: string, repo: string, options: { path?: string; ref?: string; page?: number }): Promise<Json[]> {
  const query = [options.path && `path=${encodeURIComponent(options.path)}`, options.ref && `sha=${encodeURIComponent(options.ref)}`, `per_page=30`, `page=${options.page ?? 1}`].filter(Boolean).join('&')
  return githubCall(token, 'GET', `/repos/${repo}/commits?${query}`)
}

export const createIssue = (token: string, repo: string, issue: { title: string; body: string; labels?: string[] }) => githubCall(token, 'POST', `/repos/${repo}/issues`, issue)
export const createComment = (token: string, repo: string, number: number, body: string) => githubCall(token, 'POST', `/repos/${repo}/issues/${number}/comments`, { body })

export type Edit = { path: string; content?: string; delete?: boolean }

/** The files as they are now against what the change makes of them, for the card. A file that is not there yet is created. */
export async function diffOf(token: string, repo: string, edits: Edit[], ref?: string): Promise<DiffFile[]> {
  return Promise.all(
    edits.map(async (edit) => {
      let before = ''
      let created = false
      try {
        before = (await readRepositoryFile(token, repo, edit.path, ref)).text ?? ''
      } catch (error) {
        if (!(error instanceof GitHubError) || error.status !== 404) throw error
        created = true
      }
      return { path: edit.path, before, after: edit.delete ? '' : edit.content ?? '', created }
    }),
  )
}

const slug = (text: string) => text.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40) || 'change'

/** A new branch off the default branch with one commit of the edits, and a pull request from it. The default branch is only read. */
export async function openPullRequest(token: string, repo: string, change: { title: string; body: string; message: string; edits: Edit[] }) {
  const info = await githubCall(token, 'GET', `/repos/${repo}`)
  const base: string = info.default_branch
  const head = await githubCall(token, 'GET', `/repos/${repo}/git/ref/heads/${base}`)
  const parent = await githubCall(token, 'GET', `/repos/${repo}/git/commits/${head.object.sha}`)
  const tree = await githubCall(token, 'POST', `/repos/${repo}/git/trees`, {
    base_tree: parent.tree.sha,
    tree: change.edits.map((edit) => (edit.delete ? { path: edit.path, mode: '100644', type: 'blob', sha: null } : { path: edit.path, mode: '100644', type: 'blob', content: edit.content ?? '' })),
  })
  const commit = await githubCall(token, 'POST', `/repos/${repo}/git/commits`, { message: change.message, tree: tree.sha, parents: [head.object.sha] })
  const branch = `assistant/${slug(change.title)}-${Date.now().toString(36)}`
  await githubCall(token, 'POST', `/repos/${repo}/git/refs`, { ref: `refs/heads/${branch}`, sha: commit.sha })
  const pull = await githubCall(token, 'POST', `/repos/${repo}/pulls`, { title: change.title, head: branch, base, body: change.body })
  return { pull, branch, base, commit: commit.sha as string }
}

export function pullBlock(repo: string, data: Json, branch: string, base: string, id: string, files: number, additions: number, deletions: number): Extract<Block, { type: 'pull' }> {
  return { type: 'pull', id, repo, number: data.number, title: data.title, branch, base, state: data.merged ? 'merged' : data.state === 'closed' ? 'closed' : 'open', url: data.html_url, files, additions, deletions }
}

// ======== Rendering files ========

// Makes files for answers: a PDF from HTML or markdown through the same print path as the rest of the app (printToPDF), a PNG from an SVG or an HTML
// snippet through a window nobody sees. The windows run no script and load nothing from the
// network: what the model wrote is drawn, not run.

const partition = 'assistant-render'
/** The page files the windows are showing: the only `file://` address a render window may load. A page the model wrote cannot reach any other file of the machine. */
const pages = new Set<string>()

function quiet() {
  const ses = session.fromPartition(partition)
  if (!(ses as unknown as { __quiet?: boolean }).__quiet) {
    ses.webRequest.onBeforeRequest((details, callback) => callback({ cancel: !(details.url.startsWith('data:') || pages.has(details.url)) }))
    ;(ses as unknown as { __quiet: boolean }).__quiet = true
  }
  return ses
}

/** Runs `work` on a window that shows `html` with scripts off and the network closed. */
async function onPage<T>(html: string, size: { width: number; height: number }, work: (window: BrowserWindow) => Promise<T>): Promise<T> {
  const file = path.join(app.getPath('temp'), `alfa-render-${process.pid}-${Date.now()}-${Math.random().toString(36).slice(2)}.html`)
  fs.writeFileSync(file, html)
  const address = pathToFileURL(file).href
  pages.add(address)
  const window = new BrowserWindow({
    show: false, width: size.width, height: size.height, useContentSize: true, backgroundColor: '#ffffff',
    webPreferences: { sandbox: true, javascript: false, session: quiet(), backgroundThrottling: false },
  })
  try {
    await window.loadFile(file)
    return await work(window)
  } finally {
    window.destroy()
    pages.delete(address)
    fs.rmSync(file, { force: true })
  }
}

const sheetStyle = `
  @page { size: A4; margin: 18mm 16mm }
  body { font: 11pt/1.5 -apple-system, "Helvetica Neue", Arial, sans-serif; color: #171717; margin: 0 }
  h1, h2, h3 { line-height: 1.25; margin: 1.4em 0 .5em } h1 { font-size: 20pt } h2 { font-size: 15pt } h3 { font-size: 12pt }
  table { border-collapse: collapse; width: 100%; margin: 1em 0 } th, td { border-bottom: .5pt solid #d9d9d9; padding: 4pt 6pt; text-align: left; vertical-align: top } th { font-weight: 600 }
  pre, code { font-family: ui-monospace, Menlo, monospace; font-size: 9.5pt } pre { background: #f5f5f5; padding: 8pt; white-space: pre-wrap }
  blockquote { margin: 1em 0; padding-left: 10pt; border-left: 2pt solid #d9d9d9; color: #4d4d4d } a { color: inherit }
`

/** The page for a PDF: markdown becomes HTML, HTML stays as written; either way inside one document with print styles. */
export function pageOf(source: string, format: 'html' | 'markdown', title: string): string {
  const body = format === 'markdown' ? markdownToHtml(source) : source
  if (format === 'html' && /<html[\s>]/i.test(source)) return source
  const escaped = title.replace(/&/g, '&amp;').replace(/</g, '&lt;')
  return `<!doctype html><html><head><meta charset="utf-8"><title>${escaped}</title><style>${sheetStyle}</style></head><body>${body}</body></html>`
}

export async function renderPdf(source: string, format: 'html' | 'markdown', title: string, landscape = false): Promise<Uint8Array> {
  return onPage(pageOf(source, format, title), { width: 794, height: 1123 }, (window) =>
    window.webContents.printToPDF({ pageSize: 'A4', landscape, printBackground: true, preferCSSPageSize: true, margins: { top: 0, bottom: 0, left: 0, right: 0 } }))
}

/** The size an SVG asks for (width and height, else its viewBox), in pixels. */
export function sizeOfSvg(svg: string): { width: number; height: number } | undefined {
  const head = /<svg\b[^>]*>/i.exec(svg)?.[0] ?? ''
  const unit = (value: string | undefined) => {
    const match = /^([\d.]+)\s*(mm|cm|in|pt|px)?$/.exec(value?.trim() ?? '')
    if (!match) return undefined
    const factor = { mm: 96 / 25.4, cm: 96 / 2.54, in: 96, pt: 96 / 72, px: 1 }[(match[2] ?? 'px') as 'mm']
    return Number(match[1]) * factor
  }
  const width = unit(/\swidth="([^"]+)"/.exec(head)?.[1])
  const height = unit(/\sheight="([^"]+)"/.exec(head)?.[1])
  if (width && height) return { width: Math.round(width), height: Math.round(height) }
  const box = /viewBox="\s*[-\d.]+[ ,]+[-\d.]+[ ,]+([\d.]+)[ ,]+([\d.]+)\s*"/.exec(head)
  return box ? { width: Math.round(Number(box[1])), height: Math.round(Number(box[2])) } : undefined
}

/** The picture has as many pixels as the display gives the window (twice the size on a Retina display). */
export async function renderPng(source: string, kind: 'svg' | 'html', size: { width: number; height: number }): Promise<Uint8Array> {
  const page = kind === 'svg'
    ? `<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;background:#fff}svg{display:block;width:${size.width}px;height:${size.height}px}</style></head><body>${source}</body></html>`
    : /<html[\s>]/i.test(source) ? source : `<!doctype html><html><head><meta charset="utf-8"><style>body{margin:0;font:14px/1.5 -apple-system,"Helvetica Neue",Arial,sans-serif;color:#171717}</style></head><body>${source}</body></html>`
  return onPage(page, size, async (window) => {
    await new Promise((resolve) => setTimeout(resolve, 60))
    return new Uint8Array((await window.webContents.capturePage()).toPNG())
  })
}
