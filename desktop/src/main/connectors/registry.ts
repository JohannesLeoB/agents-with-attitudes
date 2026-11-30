// The one connector mechanism: every connection is a Definition; this file keeps their values (encrypted), checks them, answers Settings with their state and runs their calls.
import type { Failure } from '../../shared/basics'
import type { ConnectorReply, ConnectorState } from '../../shared/connector_record'
import { airtable } from './airtable'
import { clickup } from './clickup'
import { clockodo } from './clockodo'
import { failureOf, refuse } from './failure'
import { google } from './google'
import { dhl } from './dhl'
import { microsoft } from './microsoft'
import * as keychain from './keychain'
import { imapInlets, mail } from './mailbox'
import { sevdesk } from './sevdesk'
import * as store from './store'
import type { Definition } from './types'

const fixed: Definition[] = [google, microsoft, clickup, clockodo, airtable, sevdesk, dhl]

/** A mail account's connection is made per account (`mail:<id>`). */
const mailPrefix = 'mail:'

export function definition(id: string): Definition {
  if (id.startsWith(mailPrefix)) return mail(id.slice(mailPrefix.length))
  return fixed.find((entry) => entry.id === id) ?? refuse('connector.fail.unknown', id)
}

/** The state of one connection: its plain values, which secret fields are filled, and the outcome of the last check. */
export async function state(id: string): Promise<ConnectorState> {
  const def = definition(id)
  let held: store.Values | undefined
  let failure: Failure['error'] | undefined
  try { held = store.read(id) } catch (error) { failure = failureOf(error) }
  const last = store.last(id)
  const visible = Object.fromEntries(def.fields.filter((field) => !field.secret && held?.[field.id] !== undefined).map((field) => [field.id, held![field.id]]))
  const filled = def.fields.filter((field) => field.secret && held?.[field.id]).map((field) => field.id)
  const offered = def.keychain && !held ? Object.keys(await keychain.held(def.id, def.keychain)).length > 0 : false
  return {
    id,
    fields: def.fields,
    values: visible,
    filled,
    status: !held || def.ready?.(held) === false ? 'notSet' : failure || (last && !last.ok) ? 'failed' : 'connected',
    account: last?.ok ? last.account : undefined,
    failure: failure ?? last?.failure,
    keychain: offered,
    browser: def.browser,
  }
}

export const states = (ids: string[]) => Promise.all(ids.map(state))

/** Every connection that can exist here: the fixed ones, and one for each mail account of the IMAP kind. */
export const known = (): string[] => [...fixed.map((entry) => entry.id), ...imapInlets().map((inlet) => mailPrefix + inlet)]

/** Runs the check of a connection with what it holds and remembers how it went. */
export async function check(id: string): Promise<ConnectorState> {
  const def = definition(id)
  const held = store.read(id)
  if (!held || def.ready?.(held) === false) return state(id)
  try {
    store.remember(id, { ok: true, account: await def.check(held, (next) => store.write(id, next)) })
  } catch (error) {
    store.remember(id, { ok: false, failure: failureOf(error) })
  }
  return state(id)
}

/** Keeps what the user entered (an empty secret leaves the kept one), then checks. */
export async function save(id: string, entered: store.Values): Promise<ConnectorState> {
  const def = definition(id)
  const held = store.read(id) ?? {}
  const next: store.Values = { ...held }
  for (const field of def.fields) {
    const value = entered[field.id]
    if (value === undefined) continue
    if (field.secret && value === '') continue
    if (value === '') delete next[field.id]
    else next[field.id] = value
  }
  const missing = def.fields.find((field) => !field.optional && !next[field.id])
  if (missing) {
    store.write(id, next)
    store.remember(id, { ok: false, failure: { key: 'connector.fail.field', args: [missing.id] } })
    return state(id)
  }
  store.write(id, next)
  return check(id)
}

export async function disconnect(id: string): Promise<ConnectorState> {
  const def = definition(id)
  try { await def.ops.signOut?.(store.read(id) ?? {}, [], () => {}) } catch { /* a service that cannot be told is still left */ }
  store.drop(id)
  return state(id)
}

/** Takes over the keys the Swift app keeps in the Keychain, then checks. */
export async function takeOver(id: string): Promise<ConnectorState> {
  const def = definition(id)
  const found = await keychain.held(def.id, def.keychain ?? [])
  if (!Object.keys(found).length) return state(id)
  return save(id, found)
}

/** Runs one call of a connection. A grant the call renewed is kept. */
export async function call(id: string, op: string, args: unknown[]): Promise<ConnectorReply<unknown>> {
  try {
    const def = definition(id)
    const run = def.ops[op] ?? refuse('connector.fail.unknown', op)
    const held = store.read(id) ?? refuse('connector.fail.notSet')
    return { value: await run(held, args, (next) => store.write(id, next)) }
  } catch (error) {
    return { error: failureOf(error) }
  }
}

/** The connections that are set up and answered the last check: what the areas call "connected". */
export const connected = (): string[] => store.ids().filter((id) => store.last(id)?.ok)
