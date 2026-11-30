// Where the connections keep what the user entered: one file in the app's support folder, every entry encrypted with Electron's safeStorage
// (the Mac's Keychain holds the key). The last check of each connection lies next to it in plain text: it holds no secret.
import { safeStorage } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import { support } from '../sqlite'
import { refuse } from './failure'
import type { Failure } from '../../shared/basics'

export type Values = Record<string, string>

const secretsFile = () => path.join(support, 'connectors.json')
const stateFile = () => path.join(support, 'connector_state.json')

function readJson<T>(file: string): Record<string, T> {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')) } catch { return {} }
}

function writeJson(file: string, value: unknown) {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  const temporary = file + '.tmp'
  fs.writeFileSync(temporary, JSON.stringify(value, null, 1), { mode: 0o600 })
  fs.renameSync(temporary, file)
}

/** What the connection holds, or nothing when it was never set up. */
export function read(id: string): Values | undefined {
  const sealed = readJson<string>(secretsFile())[id]
  if (!sealed) return undefined
  if (!safeStorage.isEncryptionAvailable()) return refuse('connector.fail.noStorage')
  try { return JSON.parse(safeStorage.decryptString(Buffer.from(sealed, 'base64'))) } catch { return refuse('connector.fail.unreadable') }
}

export function write(id: string, values: Values) {
  if (!safeStorage.isEncryptionAvailable()) return refuse('connector.fail.noStorage')
  const all = readJson<string>(secretsFile())
  all[id] = safeStorage.encryptString(JSON.stringify(values)).toString('base64')
  writeJson(secretsFile(), all)
}

export function drop(id: string) {
  const all = readJson<string>(secretsFile())
  delete all[id]
  writeJson(secretsFile(), all)
  const states = readJson<Last>(stateFile())
  delete states[id]
  writeJson(stateFile(), states)
}

/** Every connection that holds something. */
export const ids = (): string[] => Object.keys(readJson<string>(secretsFile()))

/** The outcome of the last check. */
export type Last = { ok: boolean; account?: string; failure?: Failure['error'] }

export const last = (id: string): Last | undefined => readJson<Last>(stateFile())[id]

export function remember(id: string, outcome: Last) {
  const states = readJson<Last>(stateFile())
  states[id] = outcome
  writeJson(stateFile(), states)
}
