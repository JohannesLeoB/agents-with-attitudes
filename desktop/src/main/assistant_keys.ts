// The two keys of the assistant: the Claude API key and the GitHub token. The app keeps what the user enters in Settings with Electron's safeStorage
// (the system's keychain encrypts it); nothing is ever written in plain text. A Claude key the Swift app stored in the Keychain is read as it is.
// The renderer learns only where a key is kept, never the key.
import { safeStorage } from 'electron'
import { execFile } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import { promisify } from 'node:util'
import type { KeyKind, KeyState } from '../shared/assistant_record'
import type { Result } from '../shared/basics'
import { hasTable, open, support, text } from './sqlite'

const run = promisify(execFile)
const folder = path.join(support, 'Assistant')
const file = path.join(folder, 'keys.json')
/** AppIdentity.keychainPrefix + "hub." + the connector's id: the service the Swift app stores a connector's keys under, the account is the key's name. */
const servicePrefix = 'com.johannesleoberger.alfaos.hub.'

const kept = (): Record<string, string> => {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')) } catch { return {} }
}

const protectedHere = () => {
  try { return safeStorage.isEncryptionAvailable() } catch { return false }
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
  if (process.platform !== 'darwin') return undefined
  const id = claudeConnector()
  if (!id) return undefined
  try {
    const { stdout } = await run('security', ['find-generic-password', '-s', servicePrefix + id, '-a', 'key', '-w'])
    return stdout.trim() || undefined
  } catch {
    return undefined
  }
}

function fromApp(kind: string): string | undefined {
  const stored = kept()[kind]
  if (!stored || !protectedHere()) return undefined
  try { return safeStorage.decryptString(Buffer.from(stored, 'base64')) } catch { return undefined }
}

/** The key, or undefined when none is kept. The Claude key is looked for in the app's own store, then the Swift app's Keychain item, then ANTHROPIC_API_KEY. */
export async function readKey(kind: KeyKind): Promise<string | undefined> {
  const own = fromApp(kind)
  if (own || kind !== 'claude') return own
  return (await fromKeychain()) ?? (process.env.ANTHROPIC_API_KEY || undefined)
}

export async function keyState(): Promise<KeyState> {
  const claude: KeyState['claude'] = fromApp('claude') ? 'app' : (await fromKeychain()) ? 'keychain' : process.env.ANTHROPIC_API_KEY ? 'environment' : 'none'
  const mcp = Object.fromEntries(Object.keys(kept()).filter((name) => name.startsWith('mcp:')).map((name) => [name.slice(4), !!fromApp(name)]))
  return { claude, github: fromApp('github') ? 'app' : 'none', mcp, protected: protectedHere() }
}

/** Keeps a key encrypted; an empty value forgets it. Without the system's encryption nothing is written. */
export function setKey(kind: KeyKind, value: string): Result {
  try {
    const next = kept()
    if (value.trim()) {
      if (!protectedHere()) return { error: { key: 'assistant.keys.unprotected', args: [] } }
      next[kind] = safeStorage.encryptString(value.trim()).toString('base64')
    } else delete next[kind]
    fs.mkdirSync(folder, { recursive: true })
    const temporary = file + '.saving'
    fs.writeFileSync(temporary, JSON.stringify(next), { mode: 0o600 })
    fs.renameSync(temporary, file)
    return {}
  } catch (error) {
    return { error: { key: 'settings.app.writeFailed', args: [String((error as Error).message ?? error)] } }
  }
}
