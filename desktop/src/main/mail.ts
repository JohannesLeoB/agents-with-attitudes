// Reads the mail the Swift app caches in alfa.sqlite, the way MailboxStore reads it. Read only: Swift syncs with IMAP and SMTP,
// so a local change would be overwritten. It never runs migrations and never creates a table or the file: what is missing reads as empty.
import path from 'node:path'
import { bookmarkPath } from './bookmark'
import * as settings from './settings'
import { laterFolder, outboxFolder, starredFolder, type FolderRole, type MailAccount, type MailAttachment, type MailBody, type MailFolder, type MailMessage, type MailPage } from '../shared/mail_record'
import { held } from './connectors/mailbox'
import { columns, hasTable, open as openFile, support, text } from './sqlite'
import type { DatabaseSync } from 'node:sqlite'

const open = () => openFile(path.join(support, 'alfa.sqlite'))

function reading<T>(empty: T, work: (db: DatabaseSync) => T): T {
  const db = open()
  if (!db) return empty
  try {
    return work(db)
  } finally {
    db.close()
  }
}


/** SettingsKey.mailboxNamePrefix */
const mailboxNamePrefix = 'settings.mailbox.name.'

/** The mail accounts: the connectors whose capabilities hold `mail` (ConnectorsState.configured(for: .mail)), and the time the screen counts from. */
export function accounts(): { accounts: MailAccount[]; now: string; missing?: string } {
  const now = new Date().toISOString()
  const db = open()
  if (!db) return { accounts: [], now, missing: 'alfa.sqlite' }
  try {
    if (!hasTable(db, 'inlet')) return { accounts: [], now, missing: 'inlet' }
    const found: MailAccount[] = []
    for (const row of db.prepare('select id, json from inlet order by rowid').all() as { id: string; json: unknown }[]) {
      try {
        const connector = JSON.parse(text(row.json)) as { provider?: string; capabilities?: string[]; title?: string; account?: string }
        if (connector.capabilities?.includes('mail')) {
          // MailboxStore.accounts: the name the user chose for the mailbox replaces the connector's title.
          const key = mailboxNamePrefix + row.id
          const stored = settings.read([key])[key]
          const chosen = typeof stored === 'string' ? stored.trim() : ''
          found.push({ id: row.id, provider: connector.provider ?? '', title: chosen || (connector.title ?? ''), account: connector.account ?? '', chosen })
        }
      } catch { /* an inlet the app cannot read is not listed */ }
    }
    return { accounts: found, now }
  } finally {
    db.close()
  }
}

const roles = new Set<string>(['inbox', 'sent', 'drafts', 'trash', 'spam', 'archive', 'starred', 'outbox', 'later', 'all', 'other'])

type Queued = { id: string; draft: unknown; state: string; sendAt: number | null }

/** What mail_outbox holds for the account, as InboxState.outboxSummaries splits it: planned or missed ones are "later", the rest "outbox". */
function queued(db: DatabaseSync, inlet: string, later: boolean): Queued[] {
  // The mails this app holds for the undo time (or could not send) wait in the outbox next to Swift's own.
  const own = later ? [] : held().filter((entry) => entry.inlet === inlet).map((entry): Queued => ({
    id: entry.token, draft: JSON.stringify({ to: entry.mail.to, cc: entry.mail.cc, bcc: entry.mail.bcc, subject: entry.mail.subject, body: entry.mail.text }), state: entry.failure ? 'failed' : 'held', sendAt: entry.dueAt / 1000,
  }))
  if (!hasTable(db, 'mail_outbox')) return own
  const sendAt = columns(db, 'mail_outbox').has('sendAt') ? 'sendAt' : 'null'
  const rows = db.prepare(`select id, draft, state, ${sendAt} as sendAt from mail_outbox where inlet = ? and state != 'sent' order by position`).all(inlet) as Queued[]
  const listed = rows.filter((row) => (row.state === 'planned' || row.state === 'missed') === later)
  return later ? listed.sort((a, b) => (a.sendAt ?? 0) - (b.sendAt ?? 0)) : [...own, ...listed]
}

/** The folders of one account by position; Swift's local folders are added where it adds them: starred after a non-empty list, later and outbox when something is queued. */
export function folders(inlet: string): MailFolder[] {
  return reading<MailFolder[]>([], (db) => {
    if (!hasTable(db, 'mail_folder')) return []
    const unseen = new Map<string, number>()
    if (hasTable(db, 'mail_message'))
      for (const row of db.prepare('select folder, count(*) as n from mail_message where inlet = ? and seen = 0 group by folder').all(inlet) as { folder: string; n: number }[])
        unseen.set(row.folder, row.n)
    const list: MailFolder[] = (db.prepare('select id, name, role, position from mail_folder where inlet = ? order by position').all(inlet) as
      { id: string; name: string; role: string; position: number }[])
      .map((row) => ({ id: row.id, name: row.name, role: (roles.has(row.role) ? row.role : 'other') as FolderRole, position: row.position, unseen: unseen.get(row.id) ?? 0 }))
    if (list.length && !list.some((f) => f.role === 'starred'))
      list.push({ id: starredFolder, name: '', role: 'starred', position: list.length, unseen: 0 })
    if (queued(db, inlet, true).length) list.push({ id: laterFolder, name: '', role: 'later', position: list.length, unseen: 0 })
    if (queued(db, inlet, false).length) list.push({ id: outboxFolder, name: '', role: 'outbox', position: list.length, unseen: 0 })
    return list
  })
}

/** MailboxStore.starredSelect: flagged messages outside trash and spam. */
const starredWhere = "inlet = ?1 and flags like '%flagged%' and folder not in (select id from mail_folder where inlet = ?1 and role in ('trash', 'spam'))"

function attachmentsOf(value: unknown): MailAttachment[] {
  try {
    const list = JSON.parse(text(value) || '[]') as MailAttachment[]
    return Array.isArray(list) ? list.map((a) => ({ id: String(a.id), filename: String(a.filename ?? ''), mimeType: String(a.mimeType ?? ''), sizeBytes: Number(a.sizeBytes ?? 0) })) : []
  } catch {
    return []
  }
}

/** mail_body.images: a JSON object of content id to data URL. */
function imagesOf(value: unknown): Record<string, string> {
  try {
    const found = JSON.parse(text(value) || '{}') as Record<string, unknown>
    return Object.fromEntries(Object.entries(found).filter((entry): entry is [string, string] => typeof entry[1] === 'string'))
  } catch {
    return {}
  }
}

type Row = {
  inlet: string; folder: string; id: string; subject: string; sender: string; fromRaw: string; toRaw: string; ccRaw: string; bccRaw: string; replyToRaw: string
  snippet: string; receivedAt: number | null; flags: string; seen: number; attachments: unknown
}

/** One page of a folder, newest first (receivedAt, then id), `limit` at a time from `offset`. `more` says there is another page. */
export function messages(inlet: string, folder: string, offset: number, limit: number): MailPage {
  return reading<MailPage>({ messages: [], more: false }, (db) => {
    const take = Math.max(1, Math.min(Math.floor(limit) || 200, 1000))
    const from = Math.max(0, Math.floor(offset) || 0)
    if (folder === laterFolder || folder === outboxFolder) {
      const rows = queued(db, inlet, folder === laterFolder)
      const page = rows.slice(from, from + take).map((row): MailMessage => {
        let draft: { to?: string; cc?: string; bcc?: string; subject?: string; body?: string } = {}
        try { draft = JSON.parse(text(row.draft)) } catch { /* shown empty */ }
        return {
          inlet, folder, id: row.id, subject: draft.subject ?? '', sender: '', fromRaw: '', toRaw: draft.to ?? '', ccRaw: draft.cc ?? '', bccRaw: draft.bcc ?? '', replyToRaw: '',
          snippet: draft.body ?? '', receivedAt: row.sendAt, flags: ['seen'], seen: true, attachments: [],
        }
      })
      return { messages: page, more: from + take < rows.length }
    }
    if (!hasTable(db, 'mail_message')) return { messages: [], more: false }
    const optional = (name: string) => (columns(db, 'mail_message').has(name) ? name : `'' as ${name}`)
    const select = `select inlet, folder, id, subject, sender, fromRaw, toRaw, ${optional('ccRaw')}, ${optional('bccRaw')}, ${optional('replyToRaw')}, snippet, receivedAt, flags, seen, attachments from mail_message`
    const starred = folder === starredFolder
    const rows = db.prepare(`${select} where ${starred ? starredWhere : 'inlet = ?1 and folder = ?2'} order by receivedAt desc, id desc limit ${take + 1} offset ${from}`)
      .all(...(starred ? [inlet] : [inlet, folder])) as Row[]
    return {
      messages: rows.slice(0, take).map((row) => ({
        inlet: row.inlet, folder: row.folder, id: row.id, subject: row.subject, sender: row.sender, fromRaw: row.fromRaw, toRaw: row.toRaw, ccRaw: row.ccRaw, bccRaw: row.bccRaw, replyToRaw: row.replyToRaw,
        snippet: row.snippet, receivedAt: row.receivedAt, flags: row.flags.split(',').filter(Boolean), seen: row.seen !== 0, attachments: attachmentsOf(row.attachments),
      })),
      more: rows.length > take,
    }
  })
}

const mailFolderKey = 'settings.mailStore.folder'
/** AppIdentity.mailAttachmentFolder */
const mailAttachmentFolder = 'mail-attachments'

/** AttachmentFileStore.root(for:): `mail-attachments` inside the stored bookmark's folder, or in the support folder when no bookmark is set. A bookmark that cannot be read gives none. */
function attachmentRoot(): string | undefined {
  const stored = settings.read([mailFolderKey])[mailFolderKey]
  if (stored === undefined || stored === null) return path.join(support, mailAttachmentFolder)
  const resolved = typeof stored === 'string' ? bookmarkPath(Buffer.from(stored, 'base64')) : undefined
  return resolved && path.join(resolved, mailAttachmentFolder)
}

/** The cached body of one message and the stored files of its attachments. A message Swift never opened has no body: the text is null. */
export function body(inlet: string, id: string): MailBody {
  return reading<MailBody>({ text: null, html: null, images: {}, attachments: [], files: {} }, (db) => {
    const has = hasTable(db, 'mail_body') ? columns(db, 'mail_body') : new Set<string>()
    const row = has.size
      ? db.prepare(`select text, html, ${has.has('images') ? 'images' : 'null as images'}, ${has.has('attachments') ? 'attachments' : 'null as attachments'} from mail_body where inlet = ? and id = ?`)
        .get(inlet, id) as { text: string | null; html: string | null; images: unknown; attachments: unknown } | undefined
      : undefined
    const files: Record<string, string> = {}
    if (hasTable(db, 'mail_attachment_file'))
      for (const entry of db.prepare('select attachment, path from mail_attachment_file where inlet = ? and message = ?').all(inlet, id) as { attachment: string; path: string }[])
        files[entry.attachment] = entry.path
    // Swift stores each file's path relative to the attachment folder (digest/digest/digest/name): the app hands out the full path.
    const root = attachmentRoot()
    if (root) for (const id of Object.keys(files)) if (!path.isAbsolute(files[id])) files[id] = path.join(root, files[id])
    return { text: row?.text ?? null, html: row?.html ?? null, images: imagesOf(row?.images), attachments: attachmentsOf(row?.attachments), files }
  })
}
