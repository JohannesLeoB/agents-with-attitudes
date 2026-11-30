// What Google and Microsoft share in signing in: the loopback listener, state and PKCE, turning a token answer into a grant, and renewing it with one refresh in flight per refresh token
// (a provider that rotates the refresh token would otherwise get two calls with the same one and lose the new one).
import { createHash, randomBytes } from 'node:crypto'
import http from 'node:http'
import { shell } from 'electron'
import { message } from '../settings'
import { refuse } from './failure'
import { url } from './http'
import type { Values } from './store'

export type Token = Record<string, unknown>
const renewBefore = 60_000

export function grant(values: Values, token: Token): Values {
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
export async function access(values: Values, keep: (next: Values) => void, refresh: (refreshToken: string) => Promise<Token>, shape: (values: Values, token: Token) => Values = grant): Promise<string> {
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

const page = (body: string) => `<!doctype html><meta charset="utf-8"><title></title><body style="font-family:system-ui;margin:3em">${body}</body>`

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
export async function signIn(options: {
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
    response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }).end(page(message(good ? 'google.oauth.accepted' : 'google.oauth.unreadable')))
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
