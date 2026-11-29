// Reads and writes the settings the Swift app keeps in alfa.sqlite: table `setting` (key, JSON text as BLOB, written by SettingStore)
// and the single row 'local' of `privacyPreferences` (PrivacyStore). Only one app runs at a time, so this one may write what Swift writes.
// It never runs migrations and never creates a table or the file: what is missing is reported and reads as the defaults.
import path from 'node:path'
import type { Result } from '../shared/result'
import { SETTING_KEYS } from '../shared/setting_keys'
import { columns, hasTable, open, support, text, transaction } from './sqlite'

const file = () => path.join(support, 'alfa.sqlite')
/** PrivacyStore.rowID */
const privacyRow = 'local'
/** PrivacyStore.column: the permission name the renderer uses -> the column Swift keeps it in. */
const permissionColumns: Record<string, string> = {
  mail: 'shareMail', calendar: 'shareCalendar', contacts: 'shareContacts', drive: 'shareDrive', clickUp: 'shareClickUp',
  notes: 'shareNotes', todos: 'shareTasks', catalogEstimate: 'shareCatalogCalculation', projects: 'shareStudioKnowledge',
  chat: 'shareChat', time: 'shareClockodo', earth: 'shareEarth',
}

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

/** What each permission shares; a missing row shares everything, like PrivacyStore.load. `missing` names a table or column that is not there. */
export function permissions(): { values: Record<string, boolean>; missing?: string } {
  const values = Object.fromEntries(Object.keys(permissionColumns).map((name) => [name, true]))
  const db = open(file())
  if (!db) return { values, missing: 'alfa.sqlite' }
  try {
    if (!hasTable(db, 'privacyPreferences')) return { values, missing: 'privacyPreferences' }
    const row = db.prepare('select * from privacyPreferences where id = ?').get(privacyRow) as Record<string, unknown> | undefined
    const gaps: string[] = []
    for (const [name, column] of Object.entries(permissionColumns)) {
      if (!row) break
      if (column in row) values[name] = Boolean(row[column])
      else gaps.push(column)
    }
    return gaps.length ? { values, missing: gaps.join(', ') } : { values }
  } finally {
    db.close()
  }
}

/** Stores one setting the way SettingStore.store does: INSERT OR REPLACE with the whole value as JSON text. Only the keys the settings area writes are accepted. */
export function write(key: string, value: unknown): Result {
  return refused(() => transaction(file(), (db) => {
    if (!(SETTING_KEYS as readonly string[]).includes(key)) throw new Error('unknown setting ' + key)
    if (!hasTable(db, 'setting')) throw new Error('missing table setting')
    db.prepare('insert or replace into setting (key, value) values (?, ?)').run(key, Buffer.from(JSON.stringify(value), 'utf8'))
  }))
}

/** Sets one permission's column and the row's updatedAt (seconds since 1970, as PrivacyStore.save). A missing row is made the way save makes it: everything shared. */
export function setPermission(name: string, on: boolean): Result {
  return refused(() => transaction(file(), (db) => {
    const column = permissionColumns[name]
    if (!column) throw new Error('unknown permission ' + name)
    if (!hasTable(db, 'privacyPreferences')) throw new Error('missing table privacyPreferences')
    const have = columns(db, 'privacyPreferences')
    if (!have.has(column)) throw new Error('missing column ' + column)
    const now = Date.now() / 1000
    if (!db.prepare('select 1 from privacyPreferences where id = ?').get(privacyRow)) {
      db.prepare('insert into privacyPreferences (id, updatedAt) values (?, ?)').run(privacyRow, now)
    }
    db.prepare(`update privacyPreferences set ${column} = ?, updatedAt = ? where id = ?`).run(on ? 1 : 0, now, privacyRow)
  }))
}
