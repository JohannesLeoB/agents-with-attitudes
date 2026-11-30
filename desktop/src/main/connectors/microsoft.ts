// Microsoft, as Sources/Connectors/Microsoft has it: Outlook mail only. OAuth with PKCE and a loopback redirect on `localhost` (the client from microsoft-client.json or the field),
// the mail itself over IMAP and SMTP on Office 365 with the access token (XOAUTH2). The server files sent mail itself (OutlookAccess.endpoints.serverFilesSent).
import { microsoftClient } from './company'
import { refuse } from './failure'
import * as oauth from './oauth'
import { object, send } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const hosts = {
  authorize: () => 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
  token: () => 'https://login.microsoftonline.com/common/oauth2/v2.0/token',
}

/** OAuthScope.allCases. */
const scope = ['https://outlook.office.com/IMAP.AccessAsUser.All', 'https://outlook.office.com/SMTP.Send', 'offline_access', 'openid', 'profile', 'email'].join(' ')

/** OutlookAccess.endpoints: implicit TLS on 993 for IMAP, STARTTLS on 587 for SMTP. */
const imap = { host: 'outlook.office365.com', port: 993, security: 'ssl' }
const smtp = { host: 'smtp.office365.com', port: 587, security: 'starttls' }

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

/** The grant, and the account the id token names. */
const shape = (values: Values, token: oauth.Token): Values => ({ ...oauth.grant(values, token), ...identity(typeof token.id_token === 'string' ? token.id_token : undefined) })

/** The access token while it holds, else a renewed one. Microsoft rotates the refresh token: one renewal is in flight per refresh token, and its result is kept. */
export const access = (values: Values, keep: (next: Values) => void) => oauth.access(values, keep, (refreshToken) => post(values, { refresh_token: refreshToken, grant_type: 'refresh_token' }), shape)

/** What the mail module needs to open the mailbox: the servers, the address and the token. */
export async function mailValues(values: Values, keep: (next: Values) => void): Promise<Values> {
  const token = await access(values, keep)
  return {
    address: values.address ?? '', name: values.name ?? '', username: values.address ?? '', accessToken: token, serverFiles: 'sent',
    incomingHost: imap.host, incomingPort: String(imap.port), incomingSecurity: imap.security,
    outgoingHost: smtp.host, outgoingPort: String(smtp.port), outgoingSecurity: smtp.security,
  }
}

/** SignInClient.signIn: the browser on Microsoft's page, the redirect on `localhost` (the app registration names it; the listener answers on 127.0.0.1 and ::1), the id token names the account. */
async function signIn(values: Values, keep: (next: Values) => void): Promise<string> {
  const { clientId } = client(values)
  if (!clientId) return refuse('connector.fail.field', 'clientId')
  const next = await oauth.signIn({
    authorize: hosts.authorize(),
    host: 'localhost',
    query: (redirect) => ({ client_id: clientId, redirect_uri: redirect, response_type: 'code', response_mode: 'query', scope, prompt: 'select_account' }),
    exchange: async (code, verifier, redirect) => shape(values, await post(values, { code, code_verifier: verifier, grant_type: 'authorization_code', redirect_uri: redirect })),
  })
  if (!next.address) return refuse('connector.fail.shape')
  keep(next)
  return next.address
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
