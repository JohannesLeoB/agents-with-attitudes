// The keys of the assistant: the Claude API key, the GitHub token and the token of each MCP server. They are kept the way every connection keeps its values: in the one
// encrypted store of the connections (connectors/store.ts), under the connection id `assistant`; the Swift app's Keychain item is read through the one Keychain reader
// (connectors/keychain.ts). Nothing is written in plain text. The renderer learns only where a key is kept, never the key.
import { safeStorage } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import type { KeyKind, KeyState } from '../shared/assistant_record'
import type { Result } from '../shared/basics'
import * as keychain from './connectors/keychain'
import * as secrets from './connectors/store'
import { hasTable, open, support, text } from './sqlite'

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

const kept = (): Record<string, string> => {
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
  return id ? (await keychain.held(id, ['key'])).key : undefined
}

/** The key, or undefined when none is kept. The Claude key is looked for in the app's own store, then the Swift app's Keychain item, then ANTHROPIC_API_KEY. */
export async function readKey(kind: KeyKind): Promise<string | undefined> {
  const own = kept()[kind]
  if (own || kind !== 'claude') return own
  return (await fromKeychain()) ?? (process.env.ANTHROPIC_API_KEY || undefined)
}

export async function keyState(): Promise<KeyState> {
  const own = kept()
  const claude: KeyState['claude'] = own.claude ? 'app' : (await fromKeychain()) ? 'keychain' : process.env.ANTHROPIC_API_KEY ? 'environment' : 'none'
  const mcp = Object.fromEntries(Object.keys(own).filter((name) => name.startsWith('mcp:')).map((name) => [name.slice(4), true]))
  return { claude, github: own.github ? 'app' : 'none', mcp, protected: protectedHere() }
}

/** Keeps a key encrypted; an empty value forgets it. Without the system's encryption nothing is written. */
export function setKey(kind: KeyKind, value: string): Result {
  try {
    const next = { ...kept() }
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
