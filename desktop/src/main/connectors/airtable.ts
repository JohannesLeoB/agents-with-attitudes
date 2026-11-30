// Airtable, a reader as Sources/Connectors/Airtable has it: TableClient (meta, rows by field id, long queries as listRecords) and AirtableClient (records by field name),
// both through the RequestPace that spaces the calls per base and waits out a 429.
import fs from 'node:fs'
import path from 'node:path'
import type { AirtableRecord, AirtableSpace } from '../../shared/connector_record'
import { support } from '../sqlite'
import { value as company } from './company'
import { Refused, refuse } from './failure'
import { endpoint, list, object, send, str, url, type Call, type Query } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const base = () => endpoint('airtable', 'https://api.airtable.com/v0')
const pageSize = 100
const longURL = 2000
const baseSpacing = 220
const tokenSpacing = 20
const lockout = 30
const retries = 2

const baseFree = new Map<string, number>()
const tokenFree = new Map<string, number>()
const locked = new Map<string, number>()
const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

/** RequestPace.run: calls on one base are 0.22 s apart, calls of one token 0.02 s; a 429 locks the base for Retry-After (else 30 s) and the call is made again, twice. */
async function paced(spaceId: string, token: string, make: () => Promise<Awaited<ReturnType<typeof send>>>) {
  for (let attempt = 0; ; attempt++) {
    const now = Date.now()
    const start = Math.max(now, baseFree.get(spaceId) ?? 0, tokenFree.get(token) ?? 0, locked.get(spaceId) ?? 0)
    baseFree.set(spaceId, start + baseSpacing)
    tokenFree.set(token, start + tokenSpacing)
    if (start > now) await pause(start - now)
    try {
      return await make()
    } catch (error) {
      if (!(error instanceof Refused) || error.failure.key !== 'connector.fail.status' || error.failure.args[0] !== '429') throw error
      locked.set(spaceId, Date.now() + lockout * 1000)
      if (attempt >= retries) throw error
    }
  }
}

async function call(values: Values, spaceId: string, path: string, options: Call & { query?: Query } = {}) {
  if (!values.token) return refuse('connector.fail.notSet')
  return paced(spaceId, values.token, () => send(url(base(), path, options.query), { ...options, query: undefined, headers: { Authorization: 'Bearer ' + values.token } }))
}

const meta = call

const meter = 'meta'

async function whoami(values: Values) {
  const answer = object((await meta(values, meter, 'meta/whoami')).json())
  return { id: str(answer.id) ?? refuse('connector.fail.shape'), scopes: Array.isArray(answer.scopes) ? answer.scopes.map(String) : [] }
}

async function spaces(values: Values): Promise<AirtableSpace[]> {
  const found: AirtableSpace[] = []
  let offset: string | undefined
  do {
    const page = object((await meta(values, meter, 'meta/bases', { query: { offset } })).json())
    for (const entry of list(page.bases).map(object)) found.push({ id: str(entry.id) ?? refuse('connector.fail.shape'), name: str(entry.name) ?? '', permissionLevel: str(entry.permissionLevel) })
    offset = str(page.offset)
  } while (offset)
  return found
}

const schema = async (values: Values, spaceId: string) => list(object((await meta(values, spaceId, `meta/bases/${spaceId}/tables`)).json()).tables)

/** TableClient.rows: by field id, pages of 100; a query too long for a URL goes as a POST to listRecords. */
async function rows(values: Values, spaceId: string, table: string, options: { view?: string; fieldIds?: string[]; since?: string } = {}) {
  const found: AirtableRecord[] = []
  let offset: string | undefined
  const formula = options.since ? `IS_AFTER(LAST_MODIFIED_TIME(),'${options.since}')` : undefined
  do {
    const query: Query = { pageSize, returnFieldsByFieldId: true, 'fields[]': options.fieldIds, view: options.view, filterByFormula: formula, offset }
    const target = url(base(), `${spaceId}/${encodeURIComponent(table)}`, query)
    const page = object(
      (target.length <= longURL
        ? await call(values, spaceId, `${spaceId}/${encodeURIComponent(table)}`, { query })
        : await call(values, spaceId, `${spaceId}/${encodeURIComponent(table)}/listRecords`, {
            method: 'POST',
            json: { pageSize, returnFieldsByFieldId: true, fields: options.fieldIds ?? [], view: options.view, filterByFormula: formula, offset },
          })
      ).json(),
    )
    for (const entry of list(page.records).map(object)) found.push({ id: str(entry.id) ?? refuse('connector.fail.shape'), fields: object(entry.fields ?? {}) })
    offset = str(page.offset)
  } while (offset)
  return found
}

/** AirtableClient.fetchRecords: by field name, with a formula. */
async function records(values: Values, spaceId: string, table: string, formula?: string) {
  const found: AirtableRecord[] = []
  let offset: string | undefined
  do {
    const page = object((await call(values, spaceId, `${spaceId}/${encodeURIComponent(table)}`, { query: { pageSize, offset, filterByFormula: formula || undefined } })).json())
    for (const entry of list(page.records).map(object)) found.push({ id: str(entry.id) ?? refuse('connector.fail.shape'), fields: object(entry.fields ?? {}) })
    offset = str(page.offset)
  } while (offset)
  return found
}

/** The bases the company names (company.json, keys `airtable.base.*`): key and id. */
function configured(): { key: string; id: string }[] {
  try {
    const all = JSON.parse(fs.readFileSync(path.join(support, 'company.json'), 'utf8')) as Record<string, unknown>
    return Object.entries(all).flatMap(([key, id]) => (key.startsWith('airtable.base.') && typeof id === 'string' && id ? [{ key: key.slice('airtable.base.'.length), id }] : []))
  } catch {
    return []
  }
}

export const airtable: Definition = {
  id: 'airtable',
  fields: [{ id: 'base', secret: false }, { id: 'token', secret: true }],
  keychain: ['base', 'token'],
  /** AirtableCheck: the base id looks like one (app + 12 to 19 characters); with a projects table set up, that table answers a query nobody matches, else the token's identity is read. */
  async check(values) {
    const id = values.base ?? ''
    if (!id.startsWith('app') || id.length < 15 || id.length > 22) return refuse('connector.fail.field', 'base')
    const table = company('airtable.table.projects')
    if (!table) await whoami(values)
    else await records(values, id, table, 'FALSE()')
    return id
  },
  ops: {
    whoami: (values) => whoami(values),
    spaces: (values) => spaces(values),
    schema: (values, [spaceId]) => schema(values, spaceId),
    rows: (values, [spaceId, table, options]) => rows(values, spaceId, table, options),
    records: (values, [spaceId, table, formula]) => records(values, spaceId, table, formula),
    /** The bases the company configured, with the name Airtable gives them when the key may list them. */
    async configured(values) {
      const names = new Map<string, string>()
      try { for (const space of await spaces(values)) names.set(space.id, space.name) } catch { /* the names are a courtesy */ }
      return configured().map((entry) => ({ ...entry, name: names.get(entry.id) ?? '' }))
    },
  },
}
