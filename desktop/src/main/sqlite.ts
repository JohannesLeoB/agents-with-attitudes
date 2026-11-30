// The one place that opens the SQLite files of the Swift app and reads them the way it does: paths, open, transaction, tables, columns, text. Also the one way the app reads and writes its own JSON files.
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { DatabaseSync } from 'node:sqlite'

const supportRoot = path.join(os.homedir(), 'Library/Application Support')
/** The app's own support folder. */
export const support = path.join(supportRoot, 'alfa_os')
/** Where the Stash keeps its stores. */
export const stashSupport = path.join(supportRoot, 'DIYStash')

/** Whether a file is the root itself or lies below it; the one check for every path a request hands in. */
export const within = (root: string, file: string) => file === root || file.startsWith(root + path.sep)

/** Opens a database file; `undefined` when it is not there. Only a write that asks for `create` makes the file (and its folder). */
export function open(file: string, write = false, create = false): DatabaseSync | undefined {
  if (!fs.existsSync(file)) {
    if (!(write && create)) return undefined
    fs.mkdirSync(path.dirname(file), { recursive: true })
  }
  const db = new DatabaseSync(file, write ? {} : { readOnly: true })
  db.exec('PRAGMA busy_timeout = 5000')
  return db
}

/** Reads once from a database file: what a missing file (or a missing `table`) gives is `empty`. */
export function reading<T>(file: string, empty: T, work: (db: DatabaseSync) => T, table?: string): T {
  const db = open(file)
  if (!db) return empty
  try { return !table || hasTable(db, table) ? work(db) : empty } finally { db.close() }
}

export const hasTable = (db: DatabaseSync, name: string) =>
  !!db.prepare("select 1 from sqlite_master where type = 'table' and name = ?").get(name)

export const columns = (db: DatabaseSync, table: string) =>
  new Set((db.prepare(`PRAGMA table_info(${table})`).all() as { name: string }[]).map((c) => c.name))

/** Runs one write as Swift's database does: an immediate transaction, so the two apps never interleave. With `create` a missing file is made first. A failed write is rolled back and rethrown as it was. */
export function transaction<T>(file: string, work: (db: DatabaseSync) => T, create = false): T {
  const db = open(file, true, create)
  if (!db) throw new Error('missing ' + path.basename(file))
  try {
    db.exec('BEGIN IMMEDIATE')
    try {
      const result = work(db)
      db.exec('COMMIT')
      return result
    } catch (error) {
      if (db.isTransaction) { try { db.exec('ROLLBACK') } catch { /* the original error is the one to report */ } }
      throw error
    }
  } finally {
    db.close()
  }
}

/** A stored text: Swift keeps JSON and strings as BLOBs, SQLite may hand either. */
export const text = (value: unknown) => (typeof value === 'string' ? value : value ? Buffer.from(value as Uint8Array).toString('utf8') : '')

/** A JSON file, or `empty` when it is missing or cannot be read. */
export function readJson<T>(file: string, empty: T): T {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')) } catch { return empty }
}

/** Writes a file whole: next to it first, then renamed over it, so a reader never sees half of it. Its folder is made. */
export function writeFileAtomic(file: string, data: string | Uint8Array, mode?: number) {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  const temporary = file + '.tmp'
  fs.writeFileSync(temporary, data, mode === undefined ? undefined : { mode })
  fs.renameSync(temporary, file)
}

export const writeJson = (file: string, value: unknown, indent?: number, mode?: number) => writeFileAtomic(file, JSON.stringify(value, null, indent), mode)
