// Reads and writes the settings the Swift app keeps in alfa.sqlite: table `setting` (key, JSON text as BLOB, written by SettingStore)
// and the single row 'local' of `privacyPreferences` (PrivacyStore). Only one app runs at a time, so this one may write what Swift writes.
// It never runs migrations and never creates a table or the file: what is missing is reported and reads as the defaults.
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { DatabaseSync } from 'node:sqlite'

export type Result = { error?: { key: string; args: string[] } }

const file = () => path.join(os.homedir(), 'Library/Application Support/alfa_os/alfa.sqlite')
/** PrivacyStore.rowID */
const privacyRow = 'local'
/** PrivacyStore.column: the permission name the renderer uses -> the column Swift keeps it in. */
const permissionColumns: Record<string, string> = {
  mail: 'shareMail', calendar: 'shareCalendar', contacts: 'shareContacts', drive: 'shareDrive', clickUp: 'shareClickUp',
  notes: 'shareNotes', todos: 'shareTasks', catalogEstimate: 'shareCatalogCalculation', projects: 'shareStudioKnowledge',
  chat: 'shareChat', time: 'shareClockodo', earth: 'shareEarth',
}

function open(write: boolean) {
  if (!fs.existsSync(file())) return undefined
  const db = new DatabaseSync(file(), write ? {} : { readOnly: true })
  db.exec('PRAGMA busy_timeout = 5000')
  return db
}

const hasTable = (db: DatabaseSync, name: string) =>
  !!db.prepare("select 1 from sqlite_master where type = 'table' and name = ?").get(name)

/** Runs one write as Swift's database does: an immediate transaction, so the two apps never interleave. */
function transaction<T>(work: (db: DatabaseSync) => T): T {
  const db = open(true)
  if (!db) throw new Error('missing alfa.sqlite')
  try {
    db.exec('BEGIN IMMEDIATE')
    try {
      const result = work(db)
      db.exec('COMMIT')
      return result
    } catch (error) {
      db.exec('ROLLBACK')
      throw error
    }
  } finally {
    db.close()
  }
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
  const db = open(false)
  if (!db) return {}
  try {
    if (!hasTable(db, 'setting')) return {}
    const select = db.prepare('select value from setting where key = ?')
    const found: Record<string, unknown> = {}
    for (const key of keys) {
      const row = select.get(key) as { value: Uint8Array | string } | undefined
      if (!row) continue
      const text = typeof row.value === 'string' ? row.value : Buffer.from(row.value).toString('utf8')
      try { found[key] = JSON.parse(text) } catch { found[key] = text }
    }
    return found
  } finally {
    db.close()
  }
}

/** What each permission shares; a missing row shares everything, like PrivacyStore.load. `missing` names a table or column that is not there. */
export function permissions(): { values: Record<string, boolean>; missing?: string } {
  const values = Object.fromEntries(Object.keys(permissionColumns).map((name) => [name, true]))
  const db = open(false)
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

const isObject = (value: unknown): value is Record<string, unknown> =>
  !!value && typeof value === 'object' && !Array.isArray(value)

/** Lays `change` over `stored`: objects field by field, everything else (arrays, strings, numbers) replaced. Fields only `stored` has stay as stored. */
function overlay(stored: unknown, change: unknown): unknown {
  if (!isObject(stored) || !isObject(change)) return change
  const merged: Record<string, unknown> = { ...stored }
  for (const [key, value] of Object.entries(change)) merged[key] = overlay(stored[key], value)
  return merged
}

/** Stores one setting the way SettingStore.store does: INSERT OR REPLACE with the value as JSON text.
 * A JSON object is laid over the stored one, so fields this app does not know (Swift's) are kept. */
export function write(key: string, value: unknown): Result {
  return refused(() => transaction((db) => {
    if (!hasTable(db, 'setting')) throw new Error('missing table setting')
    let result = value
    if (isObject(value)) {
      const row = db.prepare('select value from setting where key = ?').get(key) as { value: Uint8Array | string } | undefined
      if (row) {
        try { result = overlay(JSON.parse(typeof row.value === 'string' ? row.value : Buffer.from(row.value).toString('utf8')), value) } catch { /* not JSON: replaced */ }
      }
    }
    db.prepare('insert or replace into setting (key, value) values (?, ?)').run(key, Buffer.from(JSON.stringify(result), 'utf8'))
  }))
}

/** Sets one permission's column and the row's updatedAt (seconds since 1970, as PrivacyStore.save). A missing row is made the way save makes it: everything shared. */
export function setPermission(name: string, on: boolean): Result {
  return refused(() => transaction((db) => {
    const column = permissionColumns[name]
    if (!column) throw new Error('unknown permission ' + name)
    if (!hasTable(db, 'privacyPreferences')) throw new Error('missing table privacyPreferences')
    const have = new Set((db.prepare('PRAGMA table_info(privacyPreferences)').all() as { name: string }[]).map((c) => c.name))
    if (!have.has(column)) throw new Error('missing column ' + column)
    const now = Date.now() / 1000
    if (!db.prepare('select 1 from privacyPreferences where id = ?').get(privacyRow)) {
      db.prepare('insert into privacyPreferences (id, updatedAt) values (?, ?)').run(privacyRow, now)
    }
    db.prepare(`update privacyPreferences set ${column} = ?, updatedAt = ? where id = ?`).run(on ? 1 : 0, now, privacyRow)
  }))
}
