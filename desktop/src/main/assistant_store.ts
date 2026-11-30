// What the assistant keeps on disk, in the app's own folder: one JSON file per conversation (the blocks the screen shows and, per turn, the messages
// the model saw), the files an answer made, and the files the user attached. The Swift app keeps its conversations in its own Codable format with its own
// block kinds; the desktop assistant does not read them, and its files carry the version of the format so that a later reader can.
import fs from 'node:fs'
import path from 'node:path'
import type { Conversation, ConversationSummary, Turn } from '../shared/assistant_record'
import { support, within } from './sqlite'

const root = path.join(support, 'Assistant')
const conversations = path.join(root, 'Conversations')
const answers = path.join(root, 'Files')
const attachments = path.join(root, 'Attachments')

/** A conversation as stored: the screen's part, and the model's part of each turn (what came after the user's message). */
export type Stored = Conversation & { version: 1; wire: Record<string, unknown[]>; /** The server compacts this conversation's earlier turns: switched on when it grew past the model's window. */ compact?: boolean }

const fileOf = (id: string) => path.join(conversations, id.replace(/[^\w-]/g, '') + '.json')

/** One object per conversation while it is in use: a running turn, a rename, a pin, an undo and a second question all change this one object, so none of them writes over another's change.
 * It is dropped when nothing runs in the conversation any more (`release`). */
const open = new Map<string, Stored>()

const parse = (id: string): Stored | undefined => {
  try { return JSON.parse(fs.readFileSync(fileOf(id), 'utf8')) as Stored } catch { return undefined }
}

/** The conversation, from memory when it is in use, else from disk. A turn that was running when the app closed did not finish: it is settled as interrupted and its open cards as declined.
 * A turn that is running now is never touched (a conversation in memory is the live one). */
export function get(id: string): Stored | undefined {
  const have = open.get(id)
  if (have) return have
  const stored = parse(id)
  if (!stored) return undefined
  for (const turn of stored.turns)
    if (turn.status === 'running') {
      turn.status = 'failed'
      turn.blocks = turn.blocks.map((block) => (block.type === 'card' && block.state === 'pending' ? { ...block, state: 'declined' as const } : block.type === 'thinking' ? { ...block, live: false } : block))
    }
  open.set(id, stored)
  return stored
}

/** Lets go of the in-memory object when nothing is running in it. */
export const release = (id: string) => void open.delete(id)

export function write(stored: Stored) {
  fs.mkdirSync(conversations, { recursive: true })
  const file = fileOf(stored.id)
  const temporary = file + '.saving'
  fs.writeFileSync(temporary, JSON.stringify(stored))
  fs.renameSync(temporary, file)
}

export function create(id: string, title: string, area: string, now: number): Stored {
  const made: Stored = { version: 1, id, title, created: now, updated: now, pinned: false, area, mentions: [], turns: [], wire: {}, compact: false }
  open.set(id, made)
  return made
}

const previewOf = (turns: Turn[]) => {
  const last = [...turns].reverse().find((turn) => turn.blocks.some((block) => block.type === 'text'))
  const block = last?.blocks.filter((entry) => entry.type === 'text').at(-1)
  return block && block.type === 'text' ? block.text.replace(/[*_`#>|]|-{2,}/g, '').replace(/\s+/g, ' ').trim().slice(0, 140) : ''
}

export function list(running: (id: string) => boolean): ConversationSummary[] {
  if (!fs.existsSync(conversations)) return []
  const found: ConversationSummary[] = []
  for (const name of fs.readdirSync(conversations).filter((entry) => entry.endsWith('.json'))) {
    const id = name.slice(0, -5)
    const stored = open.get(id) ?? parse(id)
    if (stored) found.push({ id: stored.id, title: stored.title, created: stored.created, updated: stored.updated, pinned: stored.pinned, area: stored.area, preview: previewOf(stored.turns), turns: stored.turns.length, running: running(stored.id) })
  }
  return found.sort((a, b) => Number(b.pinned) - Number(a.pinned) || b.updated - a.updated)
}

/** Without the model's part: what the renderer needs. */
export function view(id: string): Conversation | undefined {
  const stored = get(id)
  if (!stored) return undefined
  const { version: _version, wire: _wire, compact: _compact, ...shown } = stored
  return structuredClone(shown)
}

export function change(id: string, edit: { title?: string; pinned?: boolean }) {
  const stored = get(id)
  if (!stored) return
  if (edit.title !== undefined && edit.title.trim()) stored.title = edit.title.trim()
  if (edit.pinned !== undefined) stored.pinned = edit.pinned
  write(stored)
}

/** A conversation goes aside, never away: its file moves into the folder of deleted ones. */
export function remove(id: string) {
  open.delete(id)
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
export function attach(conversation: string, id: string, name: string, bytes: Uint8Array): string {
  const folder = path.join(attachments, conversation.replace(/[^\w-]/g, ''), id.replace(/[^\w-]/g, ''))
  fs.mkdirSync(folder, { recursive: true })
  const target = path.join(folder, cleanName(name))
  fs.writeFileSync(target, bytes)
  return target
}

export const attachedFile = (conversation: string, id: string, name: string) =>
  path.join(attachments, conversation.replace(/[^\w-]/g, ''), id.replace(/[^\w-]/g, ''), cleanName(name))

/** Whether a path lies in what the assistant keeps (answers and attachments), after `..` and links are resolved. */
export function kept(file: string): boolean {
  try {
    const real = fs.realpathSync(file)
    return [answers, attachments].some((folder) => fs.existsSync(folder) && within(fs.realpathSync(folder), real))
  } catch {
    return false
  }
}
