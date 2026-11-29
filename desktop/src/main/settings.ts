// Reads and writes the settings the Swift app keeps in alfa.sqlite: table `setting` (key, JSON text as BLOB, written by SettingStore)
// and the single row 'local' of `privacyPreferences` (PrivacyStore). Only one app runs at a time, so this one may write what Swift writes.
// A write makes what it needs when it is missing, the file, the tables and the columns, in the schema of Swift's migrations; a read of what is missing gives the defaults.
import { app } from 'electron'
import path from 'node:path'
import shell from '../../../Resources/shell.localizable.json'
import stashTexts from '../../../Resources/stash.localizable.json'
import type { Result } from '../shared/basics'
import { columns, hasTable, open, support, text, transaction } from './sqlite'

// The few texts the main process shows (the native context menu, the names of fields it makes), from the same Resources files as the app.
type Entry = { de: string; en: string }
const keys = { ...(shell.keys as unknown as Record<string, Entry>), ...(stashTexts.keys as unknown as Record<string, Entry>) }

/** A text of the app's language; {1}, {2} are filled from the values. */
export function message(key: string, ...values: string[]): string {
  const language = app.getLocale().slice(0, 2) === 'en' ? 'en' : 'de'
  const found = keys[key]?.[language] ?? key
  return values.reduce((made, value, index) => made.replaceAll(`{${index + 1}}`, value), found)
}

const file = () => path.join(support, 'alfa.sqlite')
/** PrivacyStore.rowID */
const privacyRow = 'local'
/** PrivacyStore.column: the permission name the renderer uses -> the column Swift keeps it in. */
const permissionColumns: Record<string, string> = {
  mail: 'shareMail', calendar: 'shareCalendar', contacts: 'shareContacts', drive: 'shareDrive', clickUp: 'shareClickUp',
  notes: 'shareNotes', todos: 'shareTasks', catalogEstimate: 'shareCatalogCalculation', projects: 'shareStudioKnowledge',
  chat: 'shareChat', time: 'shareClockodo', earth: 'shareEarth',
}

/** The columns of Swift's `privacyPreferences` (migration `notes`, then `privacyEarth`), as definitions. */
const privacyColumns = [...Object.values(permissionColumns).map((name) => `${name} BOOLEAN NOT NULL DEFAULT 1`), 'assistantDisabled BOOLEAN NOT NULL DEFAULT 0']

function refused(work: () => void): Result {
  try {
    work()
    return {}
  } catch (error) {
    return { error: { key: 'settings.app.writeFailed', args: [String((error as Error).message ?? error)] } }
  }
}

/** The values of the keys the table holds, as parsed JSON. A key that is not there is left out. */
export function read(keys: string[]): Record<string, unknown> {
  const db = open(file())
  if (!db) return {}
  try {
    if (!hasTable(db, 'setting')) return {}
    const select = db.prepare('select value from setting where key = ?')
    const found: Record<string, unknown> = {}
    for (const key of keys) {
      const row = select.get(key) as { value: Uint8Array | string } | undefined
      if (!row) continue
      const stored = text(row.value)
      try { found[key] = JSON.parse(stored) } catch { found[key] = stored }
    }
    return found
  } finally {
    db.close()
  }
}

/** The providers of the connected services (the `inlet` table of the Swift app): clickup, clockodo, google, microsoft, imap ... */
export function services(): string[] {
  const db = open(file())
  if (!db) return []
  try {
    if (!hasTable(db, 'inlet')) return []
    return (db.prepare('select json from inlet').all() as { json: unknown }[]).flatMap((row) => {
      try { return [String(JSON.parse(text(row.json)).provider)] } catch { return [] }
    })
  } finally {
    db.close()
  }
}

/** What each permission shares; a missing row, table or column shares everything, like PrivacyStore.load. */
export function permissions(): { values: Record<string, boolean> } {
  const values = Object.fromEntries(Object.keys(permissionColumns).map((name) => [name, true]))
  const db = open(file())
  if (!db) return { values }
  try {
    if (!hasTable(db, 'privacyPreferences')) return { values }
    const row = db.prepare('select * from privacyPreferences where id = ?').get(privacyRow) as Record<string, unknown> | undefined
    if (!row) return { values }
    for (const [name, column] of Object.entries(permissionColumns)) if (column in row) values[name] = Boolean(row[column])
    return { values }
  } finally {
    db.close()
  }
}

/** Stores one setting the way SettingStore.store does: INSERT OR REPLACE with the whole value as JSON text. Any key is written; the file and the table are made when missing. */
export function write(key: string, value: unknown): Result {
  return refused(() => transaction(file(), (db) => {
    db.exec('CREATE TABLE IF NOT EXISTS setting (key TEXT PRIMARY KEY, value BLOB NOT NULL)')
    db.prepare('insert or replace into setting (key, value) values (?, ?)').run(key, Buffer.from(JSON.stringify(value), 'utf8'))
  }, true))
}

/** Sets one permission's column and the row's updatedAt (seconds since 1970, as PrivacyStore.save). A missing row is made the way save makes it: everything shared. */
export function setPermission(name: string, on: boolean): Result {
  return refused(() => transaction(file(), (db) => {
    const column = permissionColumns[name]
    if (!column) throw new Error('unknown permission ' + name)
    if (!hasTable(db, 'privacyPreferences')) db.exec(`CREATE TABLE privacyPreferences (id TEXT PRIMARY KEY, ${privacyColumns.join(', ')}, updatedAt DOUBLE NOT NULL)`)
    if (!columns(db, 'privacyPreferences').has(column)) db.exec(`ALTER TABLE privacyPreferences ADD COLUMN ${column} BOOLEAN NOT NULL DEFAULT 1`)
    const now = Date.now() / 1000
    if (!db.prepare('select 1 from privacyPreferences where id = ?').get(privacyRow)) {
      db.prepare('insert into privacyPreferences (id, updatedAt) values (?, ?)').run(privacyRow, now)
    }
    db.prepare(`update privacyPreferences set ${column} = ?, updatedAt = ? where id = ?`).run(on ? 1 : 0, now, privacyRow)
  }, true))
}
