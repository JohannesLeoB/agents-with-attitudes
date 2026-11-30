// The mails held for the undo time, kept on disk (support/outbox/<token>.json) so that quitting inside the hold loses nothing: the next start sends what is due.
// A mail that could not be sent stays here marked with its failure, until the person takes it back.
import fs from 'node:fs'
import path from 'node:path'
import type { Failure } from '../../shared/basics'
import { support } from '../sqlite'

/** A mail as it is written to disk: the attachments as base64. */
export type StoredMail = {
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

const dir = () => path.join(support, 'outbox')
const file = (token: string) => path.join(dir(), `${token.replace(/[^A-Za-z0-9-]/g, '')}.json`)

export function write(entry: Held) {
  fs.mkdirSync(dir(), { recursive: true })
  const temporary = file(entry.token) + '.tmp'
  fs.writeFileSync(temporary, JSON.stringify(entry), { mode: 0o600 })
  fs.renameSync(temporary, file(entry.token))
}

export function read(token: string): Held | undefined {
  try { return JSON.parse(fs.readFileSync(file(token), 'utf8')) } catch { return undefined }
}

export function remove(token: string) {
  fs.rmSync(file(token), { force: true })
}

export function all(): Held[] {
  try {
    return fs.readdirSync(dir()).filter((name) => name.endsWith('.json')).flatMap((name) => {
      const entry = read(name.replace(/\.json$/, ''))
      return entry ? [entry] : []
    }).sort((a, b) => a.dueAt - b.dueAt)
  } catch {
    return []
  }
}
