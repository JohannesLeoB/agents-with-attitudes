// Mail writes, as Sources/Mail has them: over IMAP and SMTP (imapflow, nodemailer) or, for a Google account, over Gmail (GmailMailClient).
// A message of an IMAP account is `uidValidity:uid:folder` (IMAPMessageReference); a Gmail message is its Gmail id and a folder is a label.
// Every change is also written into the Swift app's mail cache (alfa.sqlite), so the list shows it before the next sync.
import { ImapFlow } from 'imapflow'
import MailComposer from 'nodemailer/lib/mail-composer'
import nodemailer from 'nodemailer'
import fs from 'node:fs'
import path from 'node:path'
import type { Failure } from '../../shared/basics'
import { hasTable, open, readJson, support, text, transaction, writeJson } from '../sqlite'
import { gmail } from './google'
import { mailValues } from './microsoft'
import { type Definition, type Values, failureOf, read, refuse, write } from './registry'

export type Outgoing = {
  from: string
  to: string
  cc?: string
  bcc?: string
  subject: string
  text: string
  html?: string
  attachments: { filename: string; mimeType: string; bytes: Uint8Array }[]
}

export type Change = { seen?: boolean; flagged?: boolean; folder?: string; deleted?: boolean; /** Gmail: put the labels back to exactly these (the undo of a move). */ restoreLabels?: string[] }

/** Where a connection's values live: an account of the IMAP kind has its own, a Google account uses the Google connection. */
const connection = (inlet: string, provider: string) => (provider === 'google' || provider === 'microsoft' ? provider : `mail:${inlet}`)

/** The values a mailbox is opened with: for a Microsoft account the servers and the renewed token, else what the connection holds. */
async function opened(inlet: string, provider: string): Promise<Values> {
  const id = connection(inlet, provider)
  const values = read(id) ?? refuse('connector.fail.notSet')
  return provider === 'microsoft' ? mailValues(values, (next) => write(id, next)) : values
}

/** The provider of an account (the `inlet` table of the Swift app). */
function providerOf(inlet: string): string {
  const db = open(path.join(support, 'alfa.sqlite'))
  if (!db) return refuse('connector.fail.unknown', inlet)
  try {
    if (!hasTable(db, 'inlet')) return refuse('connector.fail.unknown', inlet)
    const row = db.prepare('select json from inlet where id = ?').get(inlet) as { json: unknown } | undefined
    if (!row) return refuse('connector.fail.unknown', inlet)
    return String(JSON.parse(text(row.json)).provider)
  } finally {
    db.close()
  }
}

/** The accounts of the IMAP kind (the `inlet` table of the Swift app): each can hold a connection for the writes. */
export function imapInlets(): string[] {
  const db = open(path.join(support, 'alfa.sqlite'))
  if (!db) return []
  try {
    if (!hasTable(db, 'inlet')) return []
    return (db.prepare('select id, json from inlet order by rowid').all() as { id: string; json: unknown }[]).flatMap((row) => {
      try { return JSON.parse(text(row.json)).provider === 'imap' ? [row.id] : [] } catch { return [] }
    })
  } finally {
    db.close()
  }
}

// ---- IMAP and SMTP

const implicitIncoming = 993
const implicitOutgoing = 465
const imapSettings = (values: Values) => {
  const port = Number(values.incomingPort) || undefined
  const security = values.incomingSecurity || (!port || port === implicitIncoming ? 'ssl' : 'starttls')
  const user = values.username || values.address
  return { host: values.incomingHost, port: port ?? (security === 'ssl' ? implicitIncoming : 143), security, user }
}
const smtpSettings = (values: Values) => {
  const port = Number(values.outgoingPort) || undefined
  const security = values.outgoingSecurity || (!port || port === implicitOutgoing ? 'ssl' : 'starttls')
  return { host: values.outgoingHost, port: port ?? (security === 'ssl' ? implicitOutgoing : 587), security, user: values.username || values.address }
}

async function withImap<T>(values: Values, work: (client: ImapFlow) => Promise<T>): Promise<T> {
  if (!values.password && !values.accessToken) return refuse('connector.fail.notSet')
  const settings = imapSettings(values)
  const client = new ImapFlow({
    host: settings.host, port: settings.port, secure: settings.security === 'ssl', doSTARTTLS: settings.security === 'starttls' ? true : undefined,
    auth: values.accessToken ? { user: settings.user, accessToken: values.accessToken } : { user: settings.user, pass: values.password }, logger: false,
  })
  client.on('error', () => {})
  try {
    await client.connect()
  } catch (error) {
    const failed = error as { authenticationFailed?: boolean }
    return failed.authenticationFailed ? refuse('connector.fail.status', 401) : refuse('connector.fail.offline')
  }
  try {
    return await work(client)
  } finally {
    await client.logout().catch(() => {})
  }
}

const transport = (values: Values) => {
  const settings = smtpSettings(values)
  return nodemailer.createTransport({
    host: settings.host, port: settings.port, secure: settings.security === 'ssl', requireTLS: settings.security === 'starttls',
    auth: values.accessToken ? { type: 'OAuth2', user: settings.user, accessToken: values.accessToken } : { user: settings.user, pass: values.password },
  })
}

/** IMAPMessageReference.decode: `uidValidity:uid:folder`, the folder may hold colons. */
function reference(id: string): { validity: number; uid: number; folder: string } {
  const parts = id.split(':')
  const validity = Number(parts[0])
  const uid = Number(parts[1])
  const folder = parts.slice(2).join(':')
  if (parts.length < 3 || !Number.isInteger(validity) || !Number.isInteger(uid) || !folder) return refuse('connector.fail.unknown', id)
  return { validity, uid, folder }
}

const flagName = { seen: '\\Seen', flagged: '\\Flagged' } as const

/** What IMAPSMTPClient.setFlags and relocate do: flags are stored on the message, a move is MOVE (or copy, mark and expunge). Answers the message's new id after a move:
 * from the server's COPYUID answer when it gives one, else by looking for the message's Message-ID in the target folder. */
async function imapChange(values: Values, id: string, next: Change): Promise<string | undefined> {
  const ref = reference(id)
  const moving = !!next.folder && next.folder !== ref.folder && !next.deleted
  let messageId: string | undefined
  let target: number | undefined
  await withImap(values, async (client) => {
    const lock = await client.getMailboxLock(ref.folder)
    try {
      if (Number((client.mailbox || undefined)?.uidValidity) !== ref.validity) return refuse('connector.fail.unknown', id)
      for (const key of ['seen', 'flagged'] as const) {
        const wanted = next[key]
        if (wanted === undefined) continue
        if (wanted) await client.messageFlagsAdd(String(ref.uid), [flagName[key]], { uid: true })
        else await client.messageFlagsRemove(String(ref.uid), [flagName[key]], { uid: true })
      }
      if (next.deleted) return void (await client.messageDelete(String(ref.uid), { uid: true }))
      if (moving) {
        messageId = (await client.fetchOne(String(ref.uid), { envelope: true }, { uid: true }) || undefined)?.envelope?.messageId
        const moved = await client.messageMove(String(ref.uid), next.folder!, { uid: true })
        target = (moved && moved.uidMap?.get(ref.uid)) || undefined
      }
    } finally {
      lock.release()
    }
  })
  if (!moving) return undefined
  return withImap(values, async (client) => {
    const lock = await client.getMailboxLock(next.folder!)
    try {
      const validity = (client.mailbox || undefined)?.uidValidity
      if (!target && messageId) {
        const found = await client.search({ header: { 'message-id': messageId } }, { uid: true })
        target = found && found.length ? Math.max(...found) : undefined
      }
      return target ? `${validity}:${target}:${next.folder}` : undefined
    } finally {
      lock.release()
    }
  })
}

/** The folder that holds sent mail: the one the server marks \Sent, else a folder named Sent. */
async function sentFolder(client: ImapFlow): Promise<string | undefined> {
  const folders = await client.list()
  return (folders.find((entry) => entry.specialUse === '\\Sent') ?? folders.find((entry) => /^sent/i.test(entry.name)))?.path
}

const composer = (mail: Outgoing, messageId: string) =>
  new MailComposer({
    from: mail.from, to: mail.to, cc: mail.cc || undefined, bcc: mail.bcc || undefined, subject: mail.subject, text: mail.text, html: mail.html || undefined,
    messageId, attachments: mail.attachments.map((a) => ({ filename: a.filename, contentType: a.mimeType, content: Buffer.from(a.bytes) })),
  })

const addresses = (field: string | undefined) => (field ?? '').split(',').map((part) => /<(.*)>/.exec(part)?.[1] ?? part).map((part) => part.trim()).filter(Boolean)

/** What a send leaves: where the Sent copy lies, or the reason the copy could not be filed (the mail itself went out). */
type Sent = { sent?: { folder: string; id: string }; copyFailed?: ReturnType<typeof failureOf> }

/** IMAPSMTPClient.send and fileSent: the message goes out over SMTP (`afterSend` hears it at once), then a copy is filed into the sent folder. A copy that fails does not make the send fail. */
async function imapSend(values: Values, mail: Outgoing, afterSend: () => void): Promise<Sent> {
  const domain = (values.address ?? 'alfa_os').split('@').pop()
  const messageId = `<${crypto.randomUUID()}@${domain}>`
  const raw = await composer(mail, messageId).compile().build()
  const envelope = { from: addresses(mail.from)[0] ?? values.address, to: [...addresses(mail.to), ...addresses(mail.cc), ...addresses(mail.bcc)] }
  try {
    await transport(values).sendMail({ envelope, raw })
  } catch (error) {
    const failed = error as { responseCode?: number; code?: string }
    return failed.code === 'EAUTH' ? refuse('connector.fail.status', 401) : failed.responseCode ? refuse('connector.fail.status', failed.responseCode) : refuse('connector.fail.offline')
  }
  afterSend()
  // A server that files sent mail itself (Outlook) is not given a copy.
  if (values.serverFiles === 'sent') return {}
  try {
    const sent = await withImap(values, async (client) => {
      const folder = await sentFolder(client)
      if (!folder) return undefined
      const filed = await client.append(folder, raw, ['\\Seen'])
      return filed && filed.uid ? { folder, id: `${filed.uidValidity}:${filed.uid}:${folder}` } : undefined
    })
    return { sent }
  } catch (error) {
    return { copyFailed: failureOf(error) }
  }
}

/** ConnectionCheck: IMAP login and the folder list, then SMTP login. */
export async function probeMail(values: Values): Promise<string | undefined> {
  for (const key of ['address', values.accessToken ? 'accessToken' : 'password', 'incomingHost', 'outgoingHost'])
    if (!values[key]) return refuse('connector.fail.field', key)
  if (!values.address.includes('@')) return refuse('connector.fail.field', 'address')
  await withImap(values, (client) => client.list())
  try {
    await transport(values).verify()
  } catch (error) {
    return (error as { code?: string }).code === 'EAUTH' ? refuse('connector.fail.status', 401) : refuse('connector.fail.offline')
  }
  return values.address
}

/** The connection of one IMAP account: `mail:<inlet>`. */
export function mail(inlet: string): Definition {
  return {
    id: `mail:${inlet}`,
    fields: [
      { id: 'address', secret: false },
      { id: 'name', secret: false, optional: true },
      { id: 'username', secret: false, optional: true },
      { id: 'password', secret: true },
      { id: 'incomingHost', secret: false },
      { id: 'incomingPort', secret: false, optional: true },
      { id: 'incomingSecurity', secret: false, optional: true },
      { id: 'outgoingHost', secret: false },
      { id: 'outgoingPort', secret: false, optional: true },
      { id: 'outgoingSecurity', secret: false, optional: true },
    ],
    check: probeMail,
    ops: {},
  }
}

// ---- Gmail

const gmailLabel = { unread: 'UNREAD', starred: 'STARRED', inbox: 'INBOX', spam: 'SPAM', trash: 'TRASH', all: 'ALL', draft: 'DRAFT', sent: 'SENT' }

/** GmailMailClient.setFlags and move, with one change: a move from label X to label Y takes X off (INBOX and SPAM stay taken off as Swift does when the message is not in a label of its own).
 * Answers the labels the message had before, for the undo (`restoreLabels`). */
async function gmailChange(values: Values, folder: string, id: string, next: Change): Promise<string[] | undefined> {
  const keep = (changed: Values) => write('google', changed)
  if (next.restoreLabels) {
    const now = await gmail.labels(values, keep, id)
    const add = next.restoreLabels.filter((label) => !now.includes(label))
    const remove = now.filter((label) => !next.restoreLabels!.includes(label))
    if (add.length || remove.length) await gmail.modify(values, keep, id, add, remove)
    return undefined
  }
  const before = next.folder || next.deleted ? await gmail.labels(values, keep, id) : undefined
  const add: string[] = []
  const remove: string[] = []
  if (next.seen !== undefined) (next.seen ? remove : add).push(gmailLabel.unread)
  if (next.flagged !== undefined) (next.flagged ? add : remove).push(gmailLabel.starred)
  if (add.length || remove.length) await gmail.modify(values, keep, id, add, remove)
  if (next.deleted) {
    await gmail.remove(values, keep, id)
    return before
  }
  const to = next.folder
  if (!to) return undefined
  // The label of the folder the mail is in (a label of its own or INBOX or SPAM) is taken off; "all mail" and the starred view are no label to take off.
  const leaving = folder && ![gmailLabel.all, gmailLabel.starred, gmailLabel.sent, gmailLabel.draft, gmailLabel.trash, to].includes(folder) ? [folder] : []
  if (to === gmailLabel.trash) await gmail.trash(values, keep, id)
  else if (to === gmailLabel.spam) await gmail.modify(values, keep, id, [gmailLabel.spam], [gmailLabel.inbox, ...leaving])
  else if (to === gmailLabel.all) await gmail.modify(values, keep, id, [], [gmailLabel.inbox, gmailLabel.spam, ...leaving])
  else if (to === gmailLabel.inbox) await gmail.modify(values, keep, id, [gmailLabel.inbox], [gmailLabel.spam, ...leaving])
  else if ([gmailLabel.starred, gmailLabel.sent, gmailLabel.draft].includes(to)) refuse('connector.fail.unknown', to)
  else await gmail.modify(values, keep, id, [to], [gmailLabel.inbox, gmailLabel.spam, ...leaving])
  return before
}

async function gmailSend(values: Values, mail: Outgoing, afterSend: () => void) {
  const raw = await composer(mail, `<${crypto.randomUUID()}@alfa_os>`).compile().build()
  await gmail.send(values, (changed) => write('google', changed), raw)
  afterSend()
}

// ---- the Swift app's cache

const cacheFile = () => path.join(support, 'alfa.sqlite')

/** Writes a change into mail_message the way a sync would find it: the flags, seen, and for a move the folder and id (also in the tables that name the message). A message the cache does not hold is left. */
function remember(inlet: string, folder: string, id: string, next: Change, movedTo?: string) {
  transaction(cacheFile(), (db) => {
    if (!hasTable(db, 'mail_message')) return
    const row = db.prepare('select flags from mail_message where inlet = ? and folder = ? and id = ?').get(inlet, folder, id) as { flags: string } | undefined
    if (!row) return
    if (next.deleted) {
      for (const table of ['mail_message', 'mail_body', 'mail_attachment_file']) {
        if (!hasTable(db, table)) continue
        db.prepare(`delete from ${table} where inlet = ? and ${table === 'mail_attachment_file' ? 'message' : 'id'} = ?`).run(inlet, id)
      }
      return
    }
    const flags = new Set(row.flags.split(',').filter(Boolean))
    if (next.seen !== undefined) (next.seen ? flags.add('seen') : flags.delete('seen'))
    if (next.flagged !== undefined) (next.flagged ? flags.add('flagged') : flags.delete('flagged'))
    db.prepare('update mail_message set flags = ?, seen = ? where inlet = ? and folder = ? and id = ?').run([...flags].join(','), flags.has('seen') ? 1 : 0, inlet, folder, id)
    if (next.folder && next.folder !== folder) {
      const now = movedTo ?? id
      db.prepare('update mail_message set folder = ?, id = ? where inlet = ? and folder = ? and id = ?').run(next.folder, now, inlet, folder, id)
      if (now !== id) {
        if (hasTable(db, 'mail_body')) db.prepare('update mail_body set id = ? where inlet = ? and id = ?').run(now, inlet, id)
        if (hasTable(db, 'mail_attachment_file')) db.prepare('update mail_attachment_file set message = ? where inlet = ? and message = ?').run(now, inlet, id)
      }
    }
  }, false)
}

// ---- the calls of the app

/** Marks a message read or flagged, moves it, or deletes it for good. Answers the message's id after a move, and for Gmail the labels it had before (give them back as `restoreLabels` to undo). */
export async function change(inlet: string, folder: string, id: string, next: Change): Promise<{ id: string; labels?: string[] }> {
  const provider = providerOf(inlet)
  const values = await opened(inlet, provider)
  let now = id
  let labels: string[] | undefined
  if (provider === 'google') labels = await gmailChange(values, folder, id, next)
  else now = (await imapChange(values, id, next)) ?? id
  try { remember(inlet, folder, id, next, now) } catch { /* the cache is a courtesy; the server has it */ }
  return { id: now, ...(labels ? { labels } : {}) }
}

/** What a held mail's outcome tells the page: the send failed, or only the Sent copy could not be filed. */
type Heard = (failure?: ReturnType<typeof failureOf>, copyFailure?: ReturnType<typeof failureOf>) => void

const timers = new Map<string, ReturnType<typeof setTimeout>>()
const heard = new Map<string, Heard>()
let anyone: Heard = () => {}
/** Who is told about a held mail that was sent after a restart, when no call is waiting for it. */
export const onSendDone = (listen: Heard) => void (anyone = listen)

const stored = (mail: Outgoing): StoredMail => ({ ...mail, attachments: mail.attachments.map((a) => ({ filename: a.filename, mimeType: a.mimeType, data: Buffer.from(a.bytes).toString('base64') })) })
const unstored = (mail: StoredMail): Outgoing => ({ ...mail, attachments: mail.attachments.map((a) => ({ filename: a.filename, mimeType: a.mimeType, bytes: Buffer.from(a.data, 'base64') })) })

/** The bytes of one attachment of a message of the account: Gmail by its attachment id, an IMAP account by the section the id names. */
export async function attachmentBytes(inlet: string, id: string, attachment: string): Promise<Buffer> {
  const provider = providerOf(inlet)
  const values = await opened(inlet, provider)
  if (provider === 'google') return gmail.attachment(values, (changed) => write('google', changed), id, attachment)
  const { uid, folder } = reference(id)
  return withImap(values, async (client) => {
    const lock = await client.getMailboxLock(folder)
    try {
      const part = await client.download(String(uid), attachment, { uid: true })
      const chunks: Buffer[] = []
      for await (const chunk of part.content ?? []) chunks.push(Buffer.from(chunk))
      return Buffer.concat(chunks)
    } finally {
      lock.release()
    }
  })
}

/** A draft in the account itself: Gmail's drafts, or the folder the server marks \Drafts for an IMAP account. */
export async function saveDraft(inlet: string, mail: Outgoing): Promise<void> {
  const provider = providerOf(inlet)
  const values = await opened(inlet, provider)
  const raw = await composer(mail, `<${crypto.randomUUID()}@alfa_os>`).compile().build()
  if (provider === 'google') return gmail.draft(values, (changed) => write('google', changed), raw)
  return withImap(values, async (client) => {
    const folders = await client.list()
    const target = (folders.find((entry) => entry.specialUse === '\\Drafts') ?? folders.find((entry) => /^draft/i.test(entry.name)))?.path
    if (!target) return refuse('connector.fail.unknown', 'Drafts')
    await client.append(target, raw, ['\\Draft', '\\Seen'])
  })
}

/** The mail goes out through the account's own way; `afterSend` runs the moment the server has taken it. */
async function transmit(inlet: string, mail: Outgoing, afterSend: () => void): Promise<Sent> {
  const provider = providerOf(inlet)
  const values = await opened(inlet, provider)
  if (provider === 'google') {
    await gmailSend(values, mail, afterSend)
    return {}
  }
  return imapSend(values, mail, afterSend)
}

/** A held mail is due: it leaves the disk once the server took it (so it can never go twice), a failure keeps it marked. */
async function fire(token: string) {
  timers.delete(token)
  const entry = readHeld(token)
  if (!entry || entry.failure) return
  const tell = heard.get(token) ?? anyone
  heard.delete(token)
  try {
    const result = await transmit(entry.inlet, unstored(entry.mail), () => removeHeld(token))
    tell(undefined, result.copyFailed)
  } catch (error) {
    writeHeld({ ...entry, failure: failureOf(error) })
    tell(failureOf(error))
  }
}

function schedule(entry: Held) {
  if (entry.failure) return
  timers.set(entry.token, setTimeout(() => void fire(entry.token), Math.max(0, entry.dueAt - Date.now())))
}

/** At the start of the app: what was held when it quit is sent when it is due. */
export function resume() {
  for (const entry of allHeld()) if (!timers.has(entry.token)) schedule(entry)
}

/** The mails waiting in their hold, or failed, for the Outbox folder. */
export const held = () => allHeld()

/** UndoSend: the message is held for `delay` seconds (on disk, so a quit does not lose it) and then sent; `unsend` inside that time takes it back. Without a delay it goes at once.
 * `done` hears how a held send went. */
export async function send(inlet: string, mail: Outgoing, delay: number, done: Heard): Promise<Sent & { held?: string }> {
  const provider = providerOf(inlet)
  await opened(inlet, provider)
  if (delay > 0) {
    const entry: Held = { token: crypto.randomUUID(), inlet, mail: stored(mail), dueAt: Date.now() + delay * 1000 }
    writeHeld(entry)
    heard.set(entry.token, done)
    schedule(entry)
    return { held: entry.token }
  }
  return transmit(inlet, mail, () => {})
}

/** Takes back a held mail, or discards one that failed; false when it is already out. */
export function unsend(token: string): boolean {
  if (!readHeld(token)) return false
  clearTimeout(timers.get(token))
  timers.delete(token)
  heard.delete(token)
  removeHeld(token)
  return true
}

// ---- The mails held for the undo time ----

// The mails held for the undo time, kept on disk (support/outbox/<token>.json) so that quitting inside the hold loses nothing: the next start sends what is due.
// A mail that could not be sent stays here marked with its failure, until the person takes it back.

/** A mail as it is written to disk: the attachments as base64. */
type StoredMail = {
  from: string
  to: string
  cc?: string
  bcc?: string
  subject: string
  text: string
  html?: string
  attachments: { filename: string; mimeType: string; data: string }[]
}

export type Held = { token: string; inlet: string; mail: StoredMail; dueAt: number; failure?: Failure['error'] }

const outboxDir = () => path.join(support, 'outbox')
const outboxFile = (token: string) => path.join(outboxDir(), `${token.replace(/[^A-Za-z0-9-]/g, '')}.json`)

function writeHeld(entry: Held) {
  writeJson(outboxFile(entry.token), entry, undefined, 0o600)
}

function readHeld(token: string): Held | undefined {
  return readJson<Held | undefined>(outboxFile(token), undefined)
}

function removeHeld(token: string) {
  fs.rmSync(outboxFile(token), { force: true })
}

function allHeld(): Held[] {
  try {
    return fs.readdirSync(outboxDir()).filter((name) => name.endsWith('.json')).flatMap((name) => {
      const entry = readHeld(name.replace(/\.json$/, ''))
      return entry ? [entry] : []
    }).sort((a, b) => a.dueAt - b.dueAt)
  } catch {
    return []
  }
}
