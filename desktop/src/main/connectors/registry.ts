// The one connector mechanism. Every connection is a Definition and every service has a file of its own (airtable, clickup, clockodo, dhl, google, mailbox, microsoft, sevdesk);
// this file is all they share: the shape of a refusal, the encrypted values a connection keeps, the HTTP call, the Keychain reader, the company's ids, the browser sign-in,
// and the registry that checks the connections, tells Settings their state, runs their calls and answers the page.
import { BrowserWindow, safeStorage, shell, type IpcMainInvokeEvent } from 'electron'
import { execFile } from 'node:child_process'
import { createHash, randomBytes } from 'node:crypto'
import http from 'node:http'
import path from 'node:path'
import type { Failure } from '../../shared/basics'
import type { ConnectorField, ConnectorReply, ConnectorState } from '../../shared/connector_record'
import { message } from '../settings'
import { readJson, support, writeJson } from '../sqlite'
import { airtable } from './airtable'
import { clickup } from './clickup'
import { clockodo } from './clockodo'
import { dhl } from './dhl'
import { google } from './google'
import * as mailbox from './mailbox'
import { imapInlets, mail } from './mailbox'
import { microsoft } from './microsoft'
import { sevdesk } from './sevdesk'

// ---- Refusal ----

// The one shape of a refusal inside the connectors: a text key with values, thrown and caught as Refused, handed to the renderer as a Failure.

export class Refused extends Error {
  constructor(readonly failure: Failure['error']) {
    super(failure.key + ' ' + failure.args.join(' '))
  }
}

export const refuse = (key: string, ...args: (string | number)[]): never => {
  throw new Refused({ key, args: args.map(String) })
}

/** What any error becomes for the renderer. */
export function failureOf(error: unknown): Failure['error'] {
  if (error instanceof Refused) return error.failure
  return { key: 'connector.fail.other', args: [String((error as Error)?.message ?? error)] }
}

// ---- Values kept ----

// Where the connections keep what the user entered: one file in the app's support folder, every entry encrypted with Electron's safeStorage
// (the Mac's Keychain holds the key). The last check of each connection lies next to it in plain text: it holds no secret.

export type Values = Record<string, string>

const secretsFile = () => path.join(support, 'connectors.json')
const stateFile = () => path.join(support, 'connector_state.json')

const sealed = () => readJson<Record<string, string>>(secretsFile(), {})
const checks = () => readJson<Record<string, Last>>(stateFile(), {})
const keepJson = (file: string, value: unknown) => writeJson(file, value, 1, 0o600)

/** What the connection holds, or nothing when it was never set up. */
export function read(id: string): Values | undefined {
  const value = sealed()[id]
  if (!value) return undefined
  if (!safeStorage.isEncryptionAvailable()) return refuse('connector.fail.noStorage')
  try { return JSON.parse(safeStorage.decryptString(Buffer.from(value, 'base64'))) } catch { return refuse('connector.fail.unreadable') }
}

export function write(id: string, values: Values) {
  if (!safeStorage.isEncryptionAvailable()) return refuse('connector.fail.noStorage')
  const all = sealed()
  all[id] = safeStorage.encryptString(JSON.stringify(values)).toString('base64')
  keepJson(secretsFile(), all)
}

export function drop(id: string) {
  const all = sealed()
  delete all[id]
  keepJson(secretsFile(), all)
  const states = checks()
  delete states[id]
  keepJson(stateFile(), states)
}

/** Every connection that holds something. */
export const ids = (): string[] => Object.keys(sealed())

/** The outcome of the last check. */
type Last = { ok: boolean; account?: string; failure?: Failure['error'] }

const lastCheck = (id: string): Last | undefined => checks()[id]

export function remember(id: string, outcome: Last) {
  const states = checks()
  states[id] = outcome
  keepJson(stateFile(), states)
}

// ---- The HTTP call ----

// The one way the connectors talk to a service: fetch with the failures the Swift clients throw (status, shape, offline).

export type Query = Record<string, string | number | boolean | undefined | (string | number | boolean)[]>

export type Call = {
  method?: string
  query?: Query
  headers?: Record<string, string>
  json?: unknown
  form?: Record<string, string>
  body?: Uint8Array
  /** Statuses that are answers, not failures. */
  accept?: number[]
}

type Answer = { status: number; body: Buffer; json: () => unknown; text: () => string }

export function url(base: string, path: string, query: Query = {}): string {
  const made = new URL(base + (path ? '/' + path.replace(/^\/+/, '') : ''))
  for (const [key, value] of Object.entries(query))
    for (const item of Array.isArray(value) ? value : [value]) if (item !== undefined) made.searchParams.append(key, String(item))
  return made.toString()
}

/** Sends one request. A status outside 200-299 (and not accepted) is refused as `connector.fail.status`, a body that is no JSON where JSON is read as `connector.fail.shape`, no network as `connector.fail.offline`. */
export async function send(target: string, call: Call = {}): Promise<Answer> {
  const headers: Record<string, string> = { ...call.headers }
  let body: string | Uint8Array | undefined
  if (call.json !== undefined) {
    headers['Content-Type'] ??= 'application/json'
    body = JSON.stringify(call.json)
  } else if (call.form) {
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
    body = new URLSearchParams(call.form).toString()
  } else if (call.body) body = call.body
  let response: Response
  try {
    response = await fetch(target, { method: call.method ?? 'GET', headers, body })
  } catch {
    return refuse('connector.fail.offline')
  }
  const bytes = Buffer.from(await response.arrayBuffer())
  if (!(response.status >= 200 && response.status < 300) && !call.accept?.includes(response.status)) return refuse('connector.fail.status', response.status)
  return {
    status: response.status,
    body: bytes,
    text: () => bytes.toString('utf8'),
    json: () => {
      try { return JSON.parse(bytes.toString('utf8')) } catch { return refuse('connector.fail.shape') }
    },
  }
}

/** The items of every page of a service that hands out a cursor: `fetch` takes the cursor (none for the first page) and answers the page's items and the cursor of the next page (none on the last). */
export async function pages<T>(fetch: (cursor: string | undefined) => Promise<{ items: T[]; next: string | undefined }>): Promise<T[]> {
  const found: T[] = []
  let cursor: string | undefined
  do {
    const page = await fetch(cursor)
    found.push(...page.items)
    cursor = page.next
  } while (cursor)
  return found
}

export const object = (value: unknown): Record<string, unknown> =>
  value && typeof value === 'object' && !Array.isArray(value) ? (value as Record<string, unknown>) : (refuse('connector.fail.shape') as never)

export const list = (value: unknown): unknown[] => (Array.isArray(value) ? value : (refuse('connector.fail.shape') as never))

export const str = (value: unknown): string | undefined => (typeof value === 'string' ? value : typeof value === 'number' ? String(value) : undefined)

export const num = (value: unknown): number | undefined => {
  if (typeof value === 'number' && Number.isFinite(value)) return value
  if (typeof value === 'string' && value.trim() && Number.isFinite(Number(value))) return Number(value)
  return undefined
}

// ---- The Keychain ----

// The one reader of the Mac's Keychain, through the `security` tool. Only the Mac has one; elsewhere nothing is found and nothing is written.
// The connections' keys are the Swift app's: KeychainStore.keychainService is `<bundle id>.hub.<connector>` with the field name as account.

const prefix = 'com.johannesleoberger.alfaos.hub.'

const security = (...args: string[]) =>
  new Promise<string | undefined>((resolve) => {
    if (process.platform !== 'darwin') return resolve(undefined)
    execFile('security', args, (error, stdout) => resolve(error ? undefined : stdout.replace(/\n$/, '')))
  })

/** An item's value, or nothing. */
export async function keychainRead(service: string, account: string): Promise<string | undefined> {
  return (await security('find-generic-password', '-s', service, '-a', account, '-w')) || undefined
}

/** Adds or replaces an item; false when the Keychain did not take it. */
export async function keychainWrite(service: string, account: string, value: string): Promise<boolean> {
  return (await security('add-generic-password', '-U', '-s', service, '-a', account, '-w', value)) !== undefined
}

export async function keychainRemove(service: string, account: string) {
  await security('delete-generic-password', '-s', service, '-a', account)
}

/** The values the Keychain holds for the named fields of a connection; a field it does not hold is left out. */
export async function keychainHeld(connector: string, names: string[]): Promise<Record<string, string>> {
  const found = await Promise.all(names.map(async (name) => [name, await keychainRead(prefix + connector, name)] as const))
  return Object.fromEntries(found.filter((entry): entry is [string, string] => entry[1] !== undefined))
}

// ---- The company's ids ----

// The company's ids (bases, tables, fields; Resources/company.example.json) live in company.json of the support folder, as CompanyValuesStore reads them.
// Google's client (google-client.json) and Drive's folders (google-drive.json) are the same kind of file.

export const supportJson = <T>(name: string, empty: T): T => readJson(path.join(support, name), empty)

/** A company value, or '' when it is not set. */
export function companyValue(key: string): string {
  const found = supportJson<Record<string, unknown>>('company.json', {})[key]
  return typeof found === 'string' ? found : ''
}

/** ClientConfigStore.load for google-client.json. */
export function googleClient(): { clientId: string; clientSecret: string } {
  const raw = supportJson<{ clientID?: string; clientSecret?: string }>('google-client.json', {})
  return { clientId: raw.clientID ?? '', clientSecret: raw.clientSecret ?? '' }
}

/** The client of the Microsoft sign-in: microsoft-client.json (OutlookAccess.clientFileName). */
export function microsoftClient(): { clientId: string } {
  return { clientId: supportJson<{ clientID?: string }>('microsoft-client.json', {}).clientID ?? '' }
}

/** DriveConfigStore.load: the Drive folder holding the projects, and the folders nothing may be uploaded into. */
export function driveConfig(): { projectsRoot: string; forbiddenFolderIDs: string[] } {
  const raw = supportJson<{ projectsRoot?: string; forbiddenFolderIDs?: string[] }>('google-drive.json', {})
  return { projectsRoot: raw.projectsRoot ?? '', forbiddenFolderIDs: raw.forbiddenFolderIDs ?? [] }
}

// ---- Browser sign-in ----

// What Google and Microsoft share in signing in: the loopback listener, state and PKCE, turning a token answer into a grant, and renewing it with one refresh in flight per refresh token
// (a provider that rotates the refresh token would otherwise get two calls with the same one and lose the new one).

export type Token = Record<string, unknown>
const renewBefore = 60_000

export function tokenGrant(values: Values, token: Token): Values {
  const access = typeof token.access_token === 'string' ? token.access_token : (refuse('connector.fail.shape') as never)
  return {
    ...values,
    accessToken: access,
    refreshToken: typeof token.refresh_token === 'string' ? token.refresh_token : (values.refreshToken ?? ''),
    expiresAt: String(Date.now() + Number(token.expires_in ?? 3600) * 1000),
  }
}

const renewals = new Map<string, Promise<Values>>()

/** The access token while it holds, else a renewed one (kept). Every caller that needs a renewal for the same refresh token waits for the one call and gets its result, even if its own copy of the values is older. */
export async function renewedAccess(values: Values, keep: (next: Values) => void, refresh: (refreshToken: string) => Promise<Token>, shape: (values: Values, token: Token) => Values = tokenGrant): Promise<string> {
  if (!values.accessToken) return refuse('connector.fail.notSet')
  if (Number(values.expiresAt ?? 0) - renewBefore > Date.now()) return values.accessToken
  const old = values.refreshToken
  if (!old) return refuse('connector.fail.signIn')
  let flight = renewals.get(old)
  if (!flight) {
    flight = refresh(old).then((token) => {
      const next = shape(values, token)
      keep(next)
      return next
    })
    renewals.set(old, flight)
    flight.catch(() => renewals.delete(old))
    setTimeout(() => renewals.delete(old), 5 * 60_000).unref()
  }
  const next = await flight
  Object.assign(values, next)
  return next.accessToken
}

const signInPage = (body: string) => `<!doctype html><meta charset="utf-8"><title></title><body style="font-family:system-ui;margin:3em">${body}</body>`

/** A loopback listener on 127.0.0.1 and, when the Mac has it, on ::1 at the same port, so a browser that resolves `localhost` either way reaches it. The redirect names `host`. */
async function listen(host: string, handler: http.RequestListener): Promise<{ redirect: string; close: () => void }> {
  const first = http.createServer(handler)
  const port = await new Promise<number>((resolve) => first.listen(0, '127.0.0.1', () => resolve((first.address() as { port: number }).port)))
  const second = http.createServer(handler)
  const six = await new Promise<boolean>((resolve) => {
    second.once('error', () => resolve(false))
    second.listen(port, '::1', () => resolve(true))
  })
  return { redirect: `http://${host}:${port}`, close: () => { first.close(); if (six) second.close() } }
}

/** SignInClient.signIn: the browser on the provider's page, the redirect on the loopback, the state checked, the code handed to `exchange` with the PKCE verifier. */
export async function signInBrowser(options: {
  authorize: string
  query: (redirect: string, pkce: { challenge: string; state: string }) => Record<string, string>
  host: string
  exchange: (code: string, verifier: string, redirect: string) => Promise<Values>
}): Promise<Values> {
  const verifier = randomBytes(64).toString('base64url')
  const challenge = createHash('sha256').update(verifier).digest('base64url')
  const state = randomBytes(16).toString('hex')
  let received: (code: string) => void = () => {}
  let refused: (error: Error) => void = () => {}
  const waiting = new Promise<string>((resolve, reject) => { received = resolve; refused = reject })
  const timer = setTimeout(() => refused(new Error('timeout')), 5 * 60_000)
  const listener = await listen(options.host, (request, response) => {
    const query = new URL(request.url ?? '/', 'http://localhost').searchParams
    const code = query.get('code')
    const good = !!code && query.get('state') === state
    response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }).end(signInPage(message(good ? 'google.oauth.accepted' : 'google.oauth.unreadable')))
    if (!code && !query.get('error')) return
    if (good) received(code)
    else refused(new Error('state'))
  })
  try {
    void shell.openExternal(url(options.authorize, '', { ...options.query(listener.redirect, { challenge, state }), state, code_challenge: challenge, code_challenge_method: 'S256' }))
    let code: string
    try { code = await waiting } catch { return refuse('connector.fail.signIn') }
    return await options.exchange(code, verifier, listener.redirect)
  } finally {
    clearTimeout(timer)
    listener.close()
  }
}

// ---- Definition ----

/** What a service connection is: the fields the user enters, how it is checked (the account it answers with, when it names one) and what it can do. */
export type Definition = {
  id: string
  fields: ConnectorField[]
  /** The field names the Swift app keeps in the Keychain under this connection; they can be taken over. */
  keychain?: string[]
  /** Signs in in the browser (OAuth). */
  browser?: boolean
  /** Whether the values suffice for a check; a connection that waits for its sign-in is not set up yet. */
  ready?: (values: Values) => boolean
  /** `keep` stores a grant the check renewed. */
  check: (values: Values, keep: (next: Values) => void) => Promise<string | undefined>
  /** The calls the app makes. `values` is what the connection holds; an operation may return a changed copy to keep (a renewed token). */
  ops: Record<string, (values: Values, args: any, keep: (next: Values) => void) => Promise<unknown>>
}

// ---- Registry ----


const fixed = (): Definition[] => [google, microsoft, clickup, clockodo, airtable, sevdesk, dhl]

/** A mail account's connection is made per account (`mail:<id>`). */
const mailPrefix = 'mail:'

function definition(id: string): Definition {
  if (id.startsWith(mailPrefix)) return mail(id.slice(mailPrefix.length))
  return fixed().find((entry) => entry.id === id) ?? refuse('connector.fail.unknown', id)
}

/** The state of one connection: its plain values, which secret fields are filled, and the outcome of the last check. */
export async function state(id: string): Promise<ConnectorState> {
  const def = definition(id)
  let held: Values | undefined
  let failure: Failure['error'] | undefined
  try { held = read(id) } catch (error) { failure = failureOf(error) }
  const last = lastCheck(id)
  const visible = Object.fromEntries(def.fields.filter((field) => !field.secret && held?.[field.id] !== undefined).map((field) => [field.id, held![field.id]]))
  const filled = def.fields.filter((field) => field.secret && held?.[field.id]).map((field) => field.id)
  const offered = def.keychain && !held ? Object.keys(await keychainHeld(def.id, def.keychain)).length > 0 : false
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
export const known = (): string[] => [...fixed().map((entry) => entry.id), ...imapInlets().map((inlet) => mailPrefix + inlet)]

/** Runs the check of a connection with what it holds and remembers how it went. */
export async function check(id: string): Promise<ConnectorState> {
  const def = definition(id)
  const held = read(id)
  if (!held || def.ready?.(held) === false) return state(id)
  try {
    remember(id, { ok: true, account: await def.check(held, (next) => write(id, next)) })
  } catch (error) {
    remember(id, { ok: false, failure: failureOf(error) })
  }
  return state(id)
}

/** Keeps what the user entered (an empty secret leaves the kept one), then checks. */
export async function save(id: string, entered: Values): Promise<ConnectorState> {
  const def = definition(id)
  const held = read(id) ?? {}
  const next: Values = { ...held }
  for (const field of def.fields) {
    const value = entered[field.id]
    if (value === undefined) continue
    if (field.secret && value === '') continue
    if (value === '') delete next[field.id]
    else next[field.id] = value
  }
  const missing = def.fields.find((field) => !field.optional && !next[field.id])
  if (missing) {
    write(id, next)
    remember(id, { ok: false, failure: { key: 'connector.fail.field', args: [missing.id] } })
    return state(id)
  }
  write(id, next)
  return check(id)
}

export async function disconnect(id: string): Promise<ConnectorState> {
  const def = definition(id)
  try { await def.ops.signOut?.(read(id) ?? {}, [], () => {}) } catch { /* a service that cannot be told is still left */ }
  drop(id)
  return state(id)
}

/** Takes over the keys the Swift app keeps in the Keychain, then checks. */
export async function takeOver(id: string): Promise<ConnectorState> {
  const def = definition(id)
  const found = await keychainHeld(def.id, def.keychain ?? [])
  if (!Object.keys(found).length) return state(id)
  return save(id, found)
}

/** Runs one call of a connection. A grant the call renewed is kept. */
export async function call(id: string, op: string, args: unknown[]): Promise<ConnectorReply<unknown>> {
  try {
    const def = definition(id)
    const run = def.ops[op] ?? refuse('connector.fail.unknown', op)
    const held = read(id) ?? refuse('connector.fail.notSet')
    return { value: await run(held, args, (next) => write(id, next)) }
  } catch (error) {
    return { error: failureOf(error) }
  }
}

/** The connections that are set up and answered the last check: what the areas call "connected". */
export const connected = (): string[] => ids().filter((id) => lastCheck(id)?.ok)

// ---- The page's calls ----


type Handle = (channel: string, work: (event: IpcMainInvokeEvent, ...args: any[]) => unknown) => void

/** A call that ends in a Failure instead of throwing, as the page reads it. */
const guarded = <T>(work: () => Promise<T> | T): Promise<T | Failure> => Promise.resolve().then(work).catch((error) => ({ error: failureOf(error) }))

export function install(handle: Handle) {
  handle('connectorsStates', () => guarded(() => states(known())))
  handle('connectorsState', (_event, id: string) => guarded(() => state(id)))
  handle('connectorsSave', (_event, id: string, values: Record<string, string>) => guarded(() => save(id, values)))
  handle('connectorsCheck', (_event, id: string) => guarded(() => check(id)))
  handle('connectorsDisconnect', (_event, id: string) => guarded(() => disconnect(id)))
  handle('connectorsTakeOver', (_event, id: string) => guarded(() => takeOver(id)))
  handle('connectorsCall', (_event, id: string, op: string, args: unknown[]) => call(id, op, args))
  handle('mailChange', (_event, inlet: string, folder: string, id: string, next: mailbox.Change) => guarded(() => mailbox.change(inlet, folder, id, next)))
  handle('mailSend', (event, inlet: string, mail: mailbox.Outgoing, delay: number) =>
    guarded(() => mailbox.send(inlet, mail, delay, (failure, copyFailure) => event.sender.send('mailSendDone', { failure: failure ?? null, copyFailure: copyFailure ?? null }))))
  handle('mailUnsend', (_event, token: string) => mailbox.unsend(token))
}

/** At the start: what was held in the outbox when the app quit is sent when due, and its outcome is told to every window. */
export function start() {
  mailbox.onSendDone((failure, copyFailure) => BrowserWindow.getAllWindows().forEach((window) => window.webContents.send('mailSendDone', { failure: failure ?? null, copyFailure: copyFailure ?? null })))
  mailbox.resume()
}

