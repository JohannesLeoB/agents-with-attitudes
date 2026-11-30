// Microsoft, as Sources/Connectors/Microsoft has it: Outlook mail only. OAuth with PKCE and a loopback redirect on `localhost` (the client from microsoft-client.json or the field),
// the mail itself over IMAP and SMTP on Office 365 with the access token (XOAUTH2). The server files sent mail itself (OutlookAccess.endpoints.serverFilesSent).
import { createHash, randomBytes } from 'node:crypto'
import { execFile } from 'node:child_process'
import http from 'node:http'
import { shell } from 'electron'
import { message } from '../settings'
import { microsoftClient } from './company'
import { refuse } from './failure'
import { endpoint, object, send, str, url } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const hosts = {
  authorize: () => endpoint('microsoft.authorize', 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize'),
  token: () => endpoint('microsoft.token', 'https://login.microsoftonline.com/common/oauth2/v2.0/token'),
}

/** OAuthScope.allCases. */
const scope = ['https://outlook.office.com/IMAP.AccessAsUser.All', 'https://outlook.office.com/SMTP.Send', 'offline_access', 'openid', 'profile', 'email'].join(' ')
const renewBefore = 60_000

/** OutlookAccess.endpoints: implicit TLS on 993, STARTTLS on 587. `ALFA_ENDPOINTS` can name another `host:port:security` for the checks. */
const server = (id: 'microsoft.imap' | 'microsoft.smtp', host: string, port: number, security: string) => {
  const own = endpoint(id, `${host}:${port}:${security}`).split(':')
  return { host: own[0], port: Number(own[1]), security: own[2] }
}

const client = (values: Values) => (values.clientId ? { clientId: values.clientId } : { clientId: microsoftClient().clientId })

async function post(values: Values, form: Record<string, string>) {
  const { clientId } = client(values)
  if (!clientId) return refuse('connector.fail.field', 'clientId')
  return object((await send(hosts.token(), { method: 'POST', form: { client_id: clientId, ...form, scope } })).json())
}

/** IdentityParser: the address and name from the id token's claims (email, else preferred_username with an @). */
function identity(idToken: string | undefined): { address: string; name: string } | undefined {
  const parts = (idToken ?? '').split('.')
  if (parts.length !== 3) return undefined
  try {
    const claims = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8')) as Record<string, unknown>
    const address = [claims.email, claims.preferred_username].map((value) => (typeof value === 'string' ? value.trim() : '')).find((value) => value.includes('@'))
    const name = typeof claims.name === 'string' ? claims.name.trim() : ''
    return address ? { address, name: name || address } : undefined
  } catch {
    return undefined
  }
}

function grant(values: Values, token: Record<string, unknown>): Values {
  const next: Values = {
    ...values,
    accessToken: str(token.access_token) ?? refuse('connector.fail.shape'),
    refreshToken: str(token.refresh_token) ?? values.refreshToken ?? '',
    expiresAt: String(Date.now() + Number(token.expires_in ?? 3600) * 1000),
  }
  const who = identity(str(token.id_token))
  if (who) Object.assign(next, who)
  return next
}

/** The access token while it holds, else a renewed one (kept). */
export async function access(values: Values, keep: (next: Values) => void): Promise<string> {
  if (!values.accessToken) return refuse('connector.fail.notSet')
  if (Number(values.expiresAt ?? 0) - renewBefore > Date.now()) return values.accessToken
  if (!values.refreshToken) return refuse('connector.fail.signIn')
  const next = grant(values, await post(values, { refresh_token: values.refreshToken, grant_type: 'refresh_token' }))
  keep(next)
  Object.assign(values, next)
  return next.accessToken
}

/** What the mail module needs to open the mailbox: the servers, the address and the token. */
export async function mailValues(values: Values, keep: (next: Values) => void): Promise<Values> {
  const token = await access(values, keep)
  const imap = server('microsoft.imap', 'outlook.office365.com', 993, 'ssl')
  const smtp = server('microsoft.smtp', 'smtp.office365.com', 587, 'starttls')
  return {
    address: values.address ?? '', name: values.name ?? '', username: values.address ?? '', accessToken: token, serverFiles: 'sent',
    incomingHost: imap.host, incomingPort: String(imap.port), incomingSecurity: imap.security,
    outgoingHost: smtp.host, outgoingPort: String(smtp.port), outgoingSecurity: smtp.security,
  }
}

function open(target: string) {
  if (process.env.ALFA_BROWSER) execFile(process.env.ALFA_BROWSER, [target], () => {})
  else void shell.openExternal(target)
}

const page = (body: string) => `<!doctype html><meta charset="utf-8"><title></title><body style="font-family:system-ui;margin:3em">${body}</body>`

/** SignInClient.signIn: the browser on Microsoft's page, the redirect on localhost, state checked, the code traded for the tokens; the id token names the account. */
async function signIn(values: Values, keep: (next: Values) => void): Promise<string> {
  const { clientId } = client(values)
  if (!clientId) return refuse('connector.fail.field', 'clientId')
  const verifier = randomBytes(64).toString('base64url')
  const challenge = createHash('sha256').update(verifier).digest('base64url')
  const state = randomBytes(16).toString('hex')
  const listener = http.createServer()
  const redirect = await new Promise<string>((resolve) => listener.listen(0, '127.0.0.1', () => resolve(`http://localhost:${(listener.address() as { port: number }).port}`)))
  try {
    const waiting = new Promise<string>((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error('timeout')), 5 * 60_000)
      listener.on('request', (request, response) => {
        const query = new URL(request.url ?? '/', redirect).searchParams
        const code = query.get('code')
        const good = !!code && query.get('state') === state
        response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }).end(page(message(good ? 'google.oauth.accepted' : 'google.oauth.unreadable')))
        if (!code && !query.get('error')) return
        clearTimeout(timer)
        if (good) resolve(code)
        else reject(new Error('state'))
      })
    })
    open(url(hosts.authorize(), '', {
      client_id: clientId, redirect_uri: redirect, response_type: 'code', response_mode: 'query', scope, code_challenge: challenge, code_challenge_method: 'S256', state, prompt: 'select_account',
    }))
    let code: string
    try { code = await waiting } catch { return refuse('connector.fail.signIn') }
    const next = grant(values, await post(values, { code, code_verifier: verifier, grant_type: 'authorization_code', redirect_uri: redirect }))
    if (!next.address) return refuse('connector.fail.shape')
    keep(next)
    return next.address
  } finally {
    listener.close()
  }
}

export const microsoft: Definition = {
  id: 'microsoft',
  fields: [{ id: 'clientId', secret: false, optional: true }],
  browser: true,
  ready: (values) => !!values.accessToken,
  /** ProbeClient: the grant gives an access token, then the mailbox is opened with it (IMAP and SMTP). */
  async check(values, keep) {
    const { probeMail } = await import('./mailbox')
    await probeMail(await mailValues(values, keep))
    return values.address
  },
  ops: {
    signIn: (values, _args, keep) => signIn(values, keep),
  },
}
