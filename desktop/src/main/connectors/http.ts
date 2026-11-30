// The one way the connectors talk to a service: fetch with the failures the Swift clients throw (status, shape, offline).
// `ALFA_ENDPOINTS` (a JSON object, id to base URL) points a connection at another server: the stub servers of the checks.
import { refuse } from './failure'

const overrides = (): Record<string, string> => {
  try { return JSON.parse(process.env.ALFA_ENDPOINTS ?? '{}') } catch { return {} }
}

/** The base URL of a service: its own, or the one `ALFA_ENDPOINTS` names. */
export const endpoint = (id: string, own: string): string => (overrides()[id] ?? own).replace(/\/+$/, '')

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

export type Answer = { status: number; body: Buffer; json: () => unknown; text: () => string }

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

export const object = (value: unknown): Record<string, unknown> =>
  value && typeof value === 'object' && !Array.isArray(value) ? (value as Record<string, unknown>) : (refuse('connector.fail.shape') as never)

export const list = (value: unknown): unknown[] => (Array.isArray(value) ? value : (refuse('connector.fail.shape') as never))

export const str = (value: unknown): string | undefined => (typeof value === 'string' ? value : typeof value === 'number' ? String(value) : undefined)

export const num = (value: unknown): number | undefined => {
  if (typeof value === 'number' && Number.isFinite(value)) return value
  if (typeof value === 'string' && value.trim() && Number.isFinite(Number(value))) return Number(value)
  return undefined
}
