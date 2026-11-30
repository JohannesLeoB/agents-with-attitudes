// Mail writes, as Sources/Mail has them: over IMAP and SMTP (imapflow, nodemailer) or, for a Google account, over Gmail (GmailMailClient).
// A message of an IMAP account is `uidValidity:uid:folder` (IMAPMessageReference); a Gmail message is its Gmail id and a folder is a label.
// Every change is also written into the Swift app's mail cache (alfa.sqlite), so the list shows it before the next sync.
import { ImapFlow } from 'imapflow'
import MailComposer from 'nodemailer/lib/mail-composer'
import nodemailer from 'nodemailer'
import path from 'node:path'
import { hasTable, open, support, text, transaction } from '../sqlite'
import { refuse, failureOf } from './failure'
import { gmail } from './google'
import { mailValues } from './microsoft'
import * as store from './store'
import type { Definition } from './types'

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

export type Change = { seen?: boolean; flagged?: boolean; folder?: string; deleted?: boolean }

/** Where a connection's values live: an account of the IMAP kind has its own, a Google account uses the Google connection. */
const connection = (inlet: string, provider: string) => (provider === 'google' || provider === 'microsoft' ? provider : `mail:${inlet}`)

/** The values a mailbox is opened with: for a Microsoft account the servers and the renewed token, else what the connection holds. */
async function opened(inlet: string, provider: string): Promise<store.Values> {
  const id = connection(inlet, provider)
  const values = store.read(id) ?? refuse('connector.fail.notSet')
  return provider === 'microsoft' ? mailValues(values, (next) => store.write(id, next)) : values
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
const imapSettings = (values: store.Values) => {
  const port = Number(values.incomingPort) || undefined
  const security = values.incomingSecurity || (!port || port === implicitIncoming ? 'ssl' : 'starttls')
  const user = values.username || values.address
  return { host: values.incomingHost, port: port ?? (security === 'ssl' ? implicitIncoming : 143), security, user }
}
const smtpSettings = (values: store.Values) => {
  const port = Number(values.outgoingPort) || undefined
  const security = values.outgoingSecurity || (!port || port === implicitOutgoing ? 'ssl' : 'starttls')
  return { host: values.outgoingHost, port: port ?? (security === 'ssl' ? implicitOutgoing : 587), security, user: values.username || values.address }
}

async function withImap<T>(values: store.Values, work: (client: ImapFlow) => Promise<T>): Promise<T> {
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

const transport = (values: store.Values) => {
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

/** What IMAPSMTPClient.setFlags and relocate do: flags are stored on the message, a move is MOVE (or copy, mark and expunge). Answers the message's new id after a move. */
async function imapChange(values: store.Values, id: string, next: Change): Promise<string | undefined> {
  const ref = reference(id)
  return withImap(values, async (client) => {
    const lock = await client.getMailboxLock(ref.folder)
    try {
      if (Number((client.mailbox || undefined)?.uidValidity) !== ref.validity) return refuse('connector.fail.unknown', id)
      for (const key of ['seen', 'flagged'] as const) {
        const wanted = next[key]
        if (wanted === undefined) continue
        if (wanted) await client.messageFlagsAdd(String(ref.uid), [flagName[key]], { uid: true })
        else await client.messageFlagsRemove(String(ref.uid), [flagName[key]], { uid: true })
      }
      if (next.deleted) {
        await client.messageDelete(String(ref.uid), { uid: true })
        return undefined
      }
      if (next.folder && next.folder !== ref.folder) {
        const moved = await client.messageMove(String(ref.uid), next.folder, { uid: true })
        const target = moved && moved.uidMap?.get(ref.uid)
        if (!target) return undefined
        const status = await client.status(next.folder, { uidValidity: true })
        return `${(status as { uidValidity?: bigint }).uidValidity}:${target}:${next.folder}`
      }
      return undefined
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

/** IMAPSMTPClient.send and fileSent: the message goes out over SMTP, a copy is filed into the sent folder. Answers where the copy lies. */
async function imapSend(values: store.Values, mail: Outgoing): Promise<{ folder: string; id: string } | undefined> {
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
  // A server that files sent mail itself (Outlook) is not given a copy.
  if (values.serverFiles === 'sent') return undefined
  return withImap(values, async (client) => {
    const folder = await sentFolder(client)
    if (!folder) return undefined
    const filed = await client.append(folder, raw, ['\\Seen'])
    return filed && filed.uid ? { folder, id: `${filed.uidValidity}:${filed.uid}:${folder}` } : undefined
  })
}

/** ConnectionCheck: IMAP login and the folder list, then SMTP login. */
export async function probeMail(values: store.Values): Promise<string | undefined> {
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

/** GmailMailClient.setFlags and move. */
async function gmailChange(values: store.Values, id: string, next: Change) {
  const keep = (changed: store.Values) => store.write('google', changed)
  const add: string[] = []
  const remove: string[] = []
  if (next.seen !== undefined) (next.seen ? remove : add).push(gmailLabel.unread)
  if (next.flagged !== undefined) (next.flagged ? add : remove).push(gmailLabel.starred)
  if (add.length || remove.length) await gmail.modify(values, keep, id, add, remove)
  if (next.deleted) return gmail.remove(values, keep, id)
  const to = next.folder
  if (!to) return
  if (to === gmailLabel.trash) await gmail.trash(values, keep, id)
  else if (to === gmailLabel.spam) await gmail.modify(values, keep, id, [gmailLabel.spam], [gmailLabel.inbox])
  else if (to === gmailLabel.all) await gmail.modify(values, keep, id, [], [gmailLabel.inbox, gmailLabel.spam])
  else if (to === gmailLabel.inbox) await gmail.modify(values, keep, id, [gmailLabel.inbox], [gmailLabel.spam])
  else if ([gmailLabel.starred, gmailLabel.sent, gmailLabel.draft].includes(to)) refuse('connector.fail.unknown', to)
  else await gmail.modify(values, keep, id, [to], [gmailLabel.inbox, gmailLabel.spam])
}

async function gmailSend(values: store.Values, mail: Outgoing) {
  const raw = await composer(mail, `<${crypto.randomUUID()}@alfa_os>`).compile().build()
  await gmail.send(values, (changed) => store.write('google', changed), raw)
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

/** Marks a message read or flagged, moves it, or deletes it for good. Answers the message's id after a move. */
export async function change(inlet: string, folder: string, id: string, next: Change): Promise<{ id: string }> {
  const provider = providerOf(inlet)
  const values = await opened(inlet, provider)
  let now = id
  if (provider === 'google') await gmailChange(values, id, next)
  else now = (await imapChange(values, id, next)) ?? id
  try { remember(inlet, folder, id, next, now) } catch { /* the cache is a courtesy; the server has it */ }
  return { id: now }
}

const pending = new Map<string, { timer: ReturnType<typeof setTimeout>; mail: Outgoing }>()

/** UndoSend: the message is held for `delay` seconds and then sent; `unsend` inside that time takes it back. Without a delay it goes at once. The sent callback hears how a held send went. */
export async function send(inlet: string, mail: Outgoing, delay: number, done: (failure?: ReturnType<typeof failureOf>) => void): Promise<{ sent?: { folder: string; id: string }; held?: string }> {
  const provider = providerOf(inlet)
  const values = await opened(inlet, provider)
  const deliver = async () => {
    if (provider === 'google') await gmailSend(values, mail)
    else return imapSend(values, mail)
    return undefined
  }
  if (delay > 0) {
    const token = crypto.randomUUID()
    const timer = setTimeout(() => {
      pending.delete(token)
      deliver().then(() => done(), (error) => done(failureOf(error)))
    }, delay * 1000)
    pending.set(token, { timer, mail })
    return { held: token }
  }
  return { sent: await deliver() }
}

/** Takes back a held message; false when it is already out. */
export function unsend(token: string): boolean {
  const held = pending.get(token)
  if (!held) return false
  clearTimeout(held.timer)
  pending.delete(token)
  return true
}

