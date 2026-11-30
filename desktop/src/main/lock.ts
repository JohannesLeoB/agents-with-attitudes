// The lock: Touch ID where the Mac has it, else the passcode the user set. The passcode is kept as a salted hash (scrypt), never as it was typed:
// in the Keychain on the Mac, in the settings table elsewhere. Nothing here decides when to lock; the page does.
import { systemPreferences } from 'electron'
import { execFile } from 'node:child_process'
import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto'
import type { Result } from '../shared/basics'
import * as settings from './settings'

const service = 'com.johannesleoberger.alfaos.lock'
const account = 'passcode'
const settingKey = 'settings.lock.passcode'

const hash = (code: string, salt: Buffer) => new Promise<Buffer>((resolve, reject) => scrypt(code, salt, 32, (error, key) => (error ? reject(error) : resolve(key))))

const security = (...args: string[]) =>
  new Promise<string | undefined>((resolve) => {
    execFile('security', args, (error, stdout) => resolve(error ? undefined : stdout.replace(/\n$/, '')))
  })

/** "salt:hash" in hex, or nothing when no passcode is set. */
async function stored(): Promise<string | undefined> {
  if (process.platform === 'darwin') return (await security('find-generic-password', '-s', service, '-a', account, '-w')) || undefined
  const value = settings.read([settingKey])[settingKey]
  return typeof value === 'string' && value ? value : undefined
}

async function keep(value: string | undefined): Promise<Result> {
  if (process.platform === 'darwin') {
    if (value === undefined) await security('delete-generic-password', '-s', service, '-a', account)
    else if ((await security('add-generic-password', '-U', '-s', service, '-a', account, '-w', value)) === undefined) return { error: { key: 'shell.lock.passcodeNotSaved', args: [] } }
    return {}
  }
  return settings.write(settingKey, value ?? '')
}

/** What the Mac and the user have to unlock with. */
export async function state() {
  return { touchID: process.platform === 'darwin' && systemPreferences.canPromptTouchID(), passcode: !!(await stored()) }
}

/** Asks for Touch ID. `refused` is a finger the Mac did not know; `cancelled` is the user closing the sheet or choosing the passcode. */
export async function touch(reason: string): Promise<'granted' | 'refused' | 'cancelled' | 'unavailable'> {
  if (process.platform !== 'darwin' || !systemPreferences.canPromptTouchID()) return 'unavailable'
  try {
    await systemPreferences.promptTouchID(reason)
    return 'granted'
  } catch (error) {
    const text = String((error as Error).message ?? error)
    if (/cancel|fallback/i.test(text)) return 'cancelled'
    return /not.*(recogni|match)|fail|authentication/i.test(text) ? 'refused' : 'cancelled'
  }
}

/** Sets the passcode; an empty one removes it. */
export async function setPasscode(code: string): Promise<Result> {
  if (!code) return keep(undefined)
  const salt = randomBytes(16)
  return keep(`${salt.toString('hex')}:${(await hash(code, salt)).toString('hex')}`)
}

export async function check(code: string): Promise<boolean> {
  const found = await stored()
  if (!found) return false
  const [salt, expected] = found.split(':')
  if (!salt || !expected) return false
  const given = await hash(code, Buffer.from(salt, 'hex'))
  const wanted = Buffer.from(expected, 'hex')
  return given.length === wanted.length && timingSafeEqual(given, wanted)
}
