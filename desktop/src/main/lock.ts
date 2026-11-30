// The lock. The main process is its authority: it knows whether the app is locked, it opens only on a Touch ID it asked for or a passcode it checked itself, and while it is locked it
// refuses the page's data calls and holds the assistant. The page decides when to lock (idle time, leaving the app, on demand) and tells; it can never tell the main process to open.
// The passcode is kept as a salted hash (scrypt), never as it was typed: in the Keychain on the Mac, in an encrypted file (safeStorage) elsewhere; never in the settings table.
import { safeStorage, systemPreferences } from 'electron'
import { execFile } from 'node:child_process'
import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import type { Result } from '../shared/basics'
import * as settings from './settings'
import { support } from './sqlite'

const service = 'com.johannesleoberger.alfaos.lock'
const account = 'passcode'
/** Where an earlier version kept the hash: read once to move it, then emptied. */
const legacyKey = 'settings.lock.passcode'
const file = () => path.join(support, 'lock.json')

const hash = (code: string, salt: Buffer) => new Promise<Buffer>((resolve, reject) => scrypt(code, salt, 32, (error, key) => (error ? reject(error) : resolve(key))))

const security = (...args: string[]) =>
  new Promise<string | undefined>((resolve) => {
    execFile('security', args, (error, stdout) => resolve(error ? undefined : stdout.replace(/\n$/, '')))
  })

/** "salt:hash" in hex, or nothing when no passcode is set. */
async function stored(): Promise<string | undefined> {
  if (process.platform === 'darwin') return (await security('find-generic-password', '-s', service, '-a', account, '-w')) || undefined
  try {
    if (safeStorage.isEncryptionAvailable()) {
      const sealed = JSON.parse(fs.readFileSync(file(), 'utf8')).passcode
      if (typeof sealed === 'string' && sealed) return safeStorage.decryptString(Buffer.from(sealed, 'base64'))
    }
  } catch { /* no file, or one that cannot be read: no passcode */ }
  return undefined
}

async function keep(value: string | undefined): Promise<Result> {
  if (process.platform === 'darwin') {
    if (value === undefined) await security('delete-generic-password', '-s', service, '-a', account)
    else if ((await security('add-generic-password', '-U', '-s', service, '-a', account, '-w', value)) === undefined) return { error: { key: 'shell.lock.passcodeNotSaved', args: [] } }
    return {}
  }
  try {
    if (value === undefined) fs.rmSync(file(), { force: true })
    else {
      if (!safeStorage.isEncryptionAvailable()) return { error: { key: 'shell.lock.passcodeNotSaved', args: [] } }
      fs.mkdirSync(path.dirname(file()), { recursive: true })
      fs.writeFileSync(file(), JSON.stringify({ passcode: safeStorage.encryptString(value).toString('base64') }), { mode: 0o600 })
    }
    return {}
  } catch {
    return { error: { key: 'shell.lock.passcodeNotSaved', args: [] } }
  }
}

/** A hash an earlier version put into the settings table is moved to where it belongs and the table's copy is emptied. */
async function migrate() {
  const old = settings.read([legacyKey])[legacyKey]
  if (typeof old !== 'string' || !old) return
  if ((await keep(old)).error) return
  settings.write(legacyKey, '')
}

const touchAvailable = () => process.platform === 'darwin' && systemPreferences.canPromptTouchID()

// ---- whether the app is locked

/** Locked until the start has read the settings: nothing opens before the lock has been decided. */
let locked = true
let begun: Promise<void> = Promise.resolve()
const listeners = new Set<() => void>()
const waiting = new Set<() => void>()
export const isLocked = () => locked
/** Runs when the lock changes (the menu follows it). */
export const onChange = (listen: () => void) => void listeners.add(listen)

function set(next: boolean) {
  if (locked === next) return
  locked = next
  listeners.forEach((listen) => listen())
  if (!next) {
    waiting.forEach((release) => release())
    waiting.clear()
  }
}

/** Resolves when the app is open: the assistant waits here while it is locked. */
export const whenOpen = (): Promise<void> => (locked ? new Promise((resolve) => waiting.add(resolve)) : Promise.resolve())

/** At the start: locked when the switch is on and there is a way to open it. A settings table that cannot be read counts as the switch being on: the app never starts open for want of reading. */
export const start = () => (begun = decide())

async function decide() {
  await migrate().catch(() => {})
  let on: boolean
  try {
    on = settings.read(['settings.lock.on'])['settings.lock.on'] === true
  } catch {
    on = true
  }
  set(on && (touchAvailable() || !!(await stored())))
}

/** The page asks to lock (idle, leaving, on demand). A lock without a way to open it is not made. */
export async function engage() {
  await begun
  if (touchAvailable() || (await stored())) set(true)
}

/** What the Mac and the user have to unlock with, and whether the app is locked. With nothing to unlock with there is nothing to ask: the app opens, no state is left that only a restart ends. */
export async function state() {
  await begun
  const touchID = touchAvailable()
  const passcode = !!(await stored())
  if (locked && !touchID && !passcode) set(false)
  return { touchID, passcode, locked }
}

/** Asks for Touch ID. `refused` is a finger the Mac did not know; `cancelled` is the user closing the sheet or choosing the passcode. Granted opens the app. */
export async function touch(reason: string): Promise<'granted' | 'refused' | 'cancelled' | 'unavailable'> {
  if (!touchAvailable()) return 'unavailable'
  try {
    await systemPreferences.promptTouchID(reason)
    set(false)
    return 'granted'
  } catch (error) {
    const text = String((error as Error).message ?? error)
    if (/cancel|fallback/i.test(text)) return 'cancelled'
    return /not.*(recogni|match)|fail|authentication/i.test(text) ? 'refused' : 'cancelled'
  }
}

// ---- wrong passcodes

/** Wrong passcodes in a row, and when the next try is allowed: from the third wrong one on the wait doubles (1 s, 2 s, 4 s ...). Kept here, so the page cannot reset it. */
let wrong = 0
let allowedAt = 0
const wait = () => Math.max(0, Math.ceil((allowedAt - Date.now()) / 1000))

/** One try of a passcode against the stored hash, with the delay rule. */
async function attempt(code: string): Promise<{ ok: boolean; wait: number }> {
  if (wait() > 0) return { ok: false, wait: wait() }
  const found = await stored()
  let ok = false
  if (found) {
    const [salt, expected] = found.split(':')
    if (salt && expected) {
      const given = await hash(code, Buffer.from(salt, 'hex'))
      const wanted = Buffer.from(expected, 'hex')
      ok = given.length === wanted.length && timingSafeEqual(given, wanted)
    }
  }
  if (ok) {
    wrong = 0
    allowedAt = 0
    return { ok, wait: 0 }
  }
  wrong++
  allowedAt = wrong >= 3 ? Date.now() + 2 ** (wrong - 3) * 1000 : 0
  return { ok, wait: wait() }
}

/** The passcode as typed: right opens the app, wrong stays shut and says how long to wait before the next try. */
export async function check(code: string): Promise<{ ok: boolean; wait: number }> {
  const result = await attempt(code)
  if (result.ok) set(false)
  return result
}

/** Sets the passcode; an empty one removes it. When there is one, the old one has to be given, and it counts as a try like any other. */
export async function setPasscode(code: string, old?: string): Promise<Result & { wait?: number }> {
  if (await stored()) {
    const result = await attempt(old ?? '')
    if (!result.ok) return { error: { key: result.wait > 0 ? 'shell.lock.passcodeWait' : 'shell.lock.passcodeOldWrong', args: [String(result.wait)] }, wait: result.wait }
  }
  if (!code) return keep(undefined)
  const salt = randomBytes(16)
  return keep(`${salt.toString('hex')}:${(await hash(code, salt)).toString('hex')}`)
}
