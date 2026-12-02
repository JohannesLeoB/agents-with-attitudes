// Google, as Sources/Connectors/Google has it: OAuth with PKCE and a loopback redirect (the client from google-client.json or the fields), Calendar v3, People v1, Drive v3 and Gmail v1.
// The tokens are kept next to the client in the connection's encrypted values; an access token that is about to end is renewed with the refresh token.
import type { CalendarEvent, DriveEntry, PeopleContact } from '../../shared/connector_record'
import { pages, type Call, type Definition, type Query, type Values, driveConfig, googleClient, list, object, refuse, renewedAccess, send, signInBrowser, str, tokenGrant, url } from './registry'

/** The services of Google by the base they answer on. */
const hosts = {
  authorize: () => 'https://accounts.google.com/o/oauth2/v2/auth',
  token: () => 'https://oauth2.googleapis.com/token',
  revoke: () => 'https://oauth2.googleapis.com/revoke',
  api: () => 'https://www.googleapis.com',
  gmail: () => 'https://gmail.googleapis.com/gmail/v1/users/me',
  people: () => 'https://people.googleapis.com/v1',
}

/** ScopeEngine.scopes with every capability: mail, calendar, contacts, files. */
const scopes = [
  'https://www.googleapis.com/auth/userinfo.email',
  'https://www.googleapis.com/auth/userinfo.profile',
  'https://www.googleapis.com/auth/gmail.modify',
  'https://www.googleapis.com/auth/calendar.readonly',
  'https://www.googleapis.com/auth/calendar.events',
  'https://www.googleapis.com/auth/contacts',
  'https://www.googleapis.com/auth/directory.readonly',
  'https://www.googleapis.com/auth/drive',
]

/** The client: what the user entered, else google-client.json. */
const client = (values: Values) => {
  const own = { clientId: values.clientId ?? '', clientSecret: values.clientSecret ?? '' }
  return own.clientId ? own : googleClient()
}

async function post(values: Values, target: string, form: Record<string, string>) {
  const { clientId, clientSecret } = client(values)
  if (!clientId) return refuse('connector.fail.field', 'clientId')
  return object((await send(target, { method: 'POST', form: { client_id: clientId, ...form, ...(clientSecret ? { client_secret: clientSecret } : {}) } })).json())
}

/** TokenClient.accessToken: the kept token while it holds, else a renewed one (one renewal in flight per refresh token, kept). */
const access = (values: Values, keep: (next: Values) => void) => renewedAccess(values, keep, (refreshToken) => post(values, hosts.token(), { refresh_token: refreshToken, grant_type: 'refresh_token' }))

async function call(values: Values, keep: (next: Values) => void, target: string, options: Call = {}) {
  const token = await access(values, keep)
  return send(target, { ...options, headers: { ...options.headers, Authorization: 'Bearer ' + token } })
}

/** SignInClient.signIn: the browser on Google's page, the redirect on 127.0.0.1, the code traded for the tokens. */
async function signIn(values: Values, keep: (next: Values) => void): Promise<string> {
  const { clientId } = client(values)
  if (!clientId) return refuse('connector.fail.field', 'clientId')
  const next = await signInBrowser({
    authorize: hosts.authorize(),
    host: '127.0.0.1',
    query: (redirect) => ({ client_id: clientId, redirect_uri: redirect, response_type: 'code', scope: scopes.join(' '), access_type: 'offline', prompt: 'select_account consent' }),
    exchange: async (code, verifier, redirect) => tokenGrant(values, await post(values, hosts.token(), { code, code_verifier: verifier, grant_type: 'authorization_code', redirect_uri: redirect })),
  })
  keep(next)
  Object.assign(values, next)
  return account(values, keep)
}

async function account(values: Values, keep: (next: Values) => void): Promise<string> {
  const info = object((await call(values, keep, url(hosts.api(), 'oauth2/v2/userinfo'))).json())
  return str(info.email) ?? refuse('connector.fail.shape')
}

/** The ISO text of a calendar time: a date-time as it is, a whole day as its date. */
const moment = (value: unknown): { at?: string; allDay: boolean } => {
  const entry = value && typeof value === 'object' ? (value as Record<string, unknown>) : {}
  return { at: str(entry.dateTime) ?? str(entry.date), allDay: str(entry.dateTime) === undefined }
}

const encodeId = (id: string) => id.replace(/[^A-Za-z0-9]/g, (char) => encodeURIComponent(char))

async function calendars(values: Values, keep: (next: Values) => void) {
  const answer = await call(values, keep, url(hosts.api(), 'calendar/v3/users/me/calendarList', { minAccessRole: 'reader', showHidden: false, maxResults: 250 }))
  return list(object(answer.json()).items).map((value) => {
    const entry = object(value)
    const id = str(entry.id) ?? refuse('connector.fail.shape')
    return { id, title: str(entry.summaryOverride) ?? str(entry.summary) ?? id }
  })
}

/** CalendarClient.upcomingEvents: the next 20 from now, in start order, optionally within some days and matching a query. */
async function events(values: Values, keep: (next: Values) => void, calendar = 'primary', query?: string, withinDays?: number): Promise<CalendarEvent[]> {
  const now = new Date()
  const items: Query = { singleEvents: true, orderBy: 'startTime', timeMin: now.toISOString().replace(/\.\d+Z$/, 'Z'), maxResults: 20 }
  if (withinDays !== undefined) items.timeMax = new Date(now.getTime() + withinDays * 86_400_000).toISOString().replace(/\.\d+Z$/, 'Z')
  if (query) items.q = query
  const answer = await call(values, keep, url(hosts.api(), `calendar/v3/calendars/${encodeId(calendar)}/events`, items))
  return list(object(answer.json()).items).map((value): CalendarEvent => {
    const entry = object(value)
    const start = moment(entry.start)
    return {
      id: `${calendar}#${str(entry.id) ?? refuse('connector.fail.shape')}`,
      title: str(entry.summary) ?? '',
      start: start.at,
      end: moment(entry.end).at,
      allDay: start.allDay,
      location: str(entry.location),
      calendar,
      link: str(entry.htmlLink),
    }
  })
}

/** CalendarClient.insert: an appointment in the primary calendar; answers its link. */
async function insertEvent(values: Values, keep: (next: Values) => void, event: { title: string; start: string; end: string; allDay: boolean; location?: string; details?: string; guests?: string[] }) {
  const time = (value: string) => (event.allDay ? { date: value.slice(0, 10) } : { dateTime: value })
  const body: Record<string, unknown> = { summary: event.title, start: time(event.start), end: time(event.end) }
  if (event.location) body.location = event.location
  if (event.details) body.description = event.details
  if (event.guests?.length) body.attendees = event.guests.map((email) => ({ email }))
  const answer = await call(values, keep, url(hosts.api(), 'calendar/v3/calendars/primary/events'), { method: 'POST', json: body })
  return str(object(answer.json()).htmlLink)
}

const readMask = 'names,emailAddresses,phoneNumbers,organizations'

function person(value: unknown): PeopleContact {
  const entry = object(value ?? {})
  const first = (key: string, field: string) => {
    const items = Array.isArray(entry[key]) ? (entry[key] as unknown[]) : []
    return items[0] && typeof items[0] === 'object' ? str((items[0] as Record<string, unknown>)[field]) : undefined
  }
  return { id: str(entry.resourceName) ?? '', name: first('names', 'displayName') ?? '', email: first('emailAddresses', 'value'), phone: first('phoneNumbers', 'value'), organization: first('organizations', 'name') }
}

/** ContactsClient.searchContacts: a first empty search warms the index, an empty answer is asked once more. */
async function searchContacts(values: Values, keep: (next: Values) => void, raw: string): Promise<PeopleContact[]> {
  const query = raw.replace(/_/g, ' ').split(/\s+/).filter(Boolean).join(' ')
  if (!query) return []
  const search = async (text: string) => {
    const answer = await call(values, keep, url(hosts.people(), 'people:searchContacts', { query: text, readMask }))
    const results = object(answer.json()).results
    return (Array.isArray(results) ? results : []).map((result) => person(object(result).person))
  }
  try { await search('') } catch { /* the warm-up may fail */ }
  let found = await search(query)
  if (!found.length) {
    await new Promise((resolve) => setTimeout(resolve, 500))
    found = await search(query)
  }
  return found
}

/** ContactsClient.allContacts: the connections of the user, pages of 1000. */
const allContacts = (values: Values, keep: (next: Values) => void): Promise<PeopleContact[]> =>
  pages(async (token) => {
    const answer = object((await call(values, keep, url(hosts.people(), 'people/me/connections', { personFields: 'names,emailAddresses', pageSize: 1000, pageToken: token }))).json())
    return { items: (Array.isArray(answer.connections) ? answer.connections : []).map(person), next: str(answer.nextPageToken) || undefined }
  })

async function createContact(values: Values, keep: (next: Values) => void, draft: { givenName: string; familyName?: string; email?: string; phone?: string; organization?: string }) {
  const body: Record<string, unknown> = { names: [{ givenName: draft.givenName, familyName: draft.familyName ?? '' }] }
  if (draft.email) body.emailAddresses = [{ value: draft.email }]
  if (draft.phone) body.phoneNumbers = [{ value: draft.phone }]
  if (draft.organization) body.organizations = [{ name: draft.organization }]
  await call(values, keep, url(hosts.people(), 'people:createContact'), { method: 'POST', json: body })
  return true
}

const folderMime = 'application/vnd.google-apps.folder'

/** DriveClient.listFolder: the children of a folder (not trashed), folders first, pages of 100. */
const listFolder = (values: Values, keep: (next: Values) => void, folder: string): Promise<DriveEntry[]> =>
  pages(async (token) => {
    const answer = object((await call(values, keep, url(hosts.api(), 'drive/v3/files', {
      q: `'${folder}' in parents and trashed=false`, fields: 'nextPageToken,files(id,name,mimeType,modifiedTime,webViewLink,size)', pageSize: 100,
      orderBy: 'folder,name', supportsAllDrives: true, includeItemsFromAllDrives: true, pageToken: token,
    }))).json())
    const items = list(answer.files).map((value): DriveEntry => {
      const entry = object(value)
      const size = str(entry.size)
      return {
        id: str(entry.id) ?? refuse('connector.fail.shape'), name: str(entry.name) ?? '', mimeType: str(entry.mimeType) ?? '', folder: str(entry.mimeType) === folderMime,
        modified: str(entry.modifiedTime), link: str(entry.webViewLink), size: size !== undefined && Number.isInteger(Number(size)) ? Number(size) : undefined,
      }
    })
    return { items, next: str(answer.nextPageToken) || undefined }
  })

const listDrives = (values: Values, keep: (next: Values) => void) =>
  pages(async (token) => {
    const answer = object((await call(values, keep, url(hosts.api(), 'drive/v3/drives', { pageSize: 100, fields: 'nextPageToken,drives(id,name)', pageToken: token }))).json())
    const items = list(answer.drives).map((value) => {
      const entry = object(value)
      return { id: str(entry.id) ?? refuse('connector.fail.shape'), name: str(entry.name) ?? '' }
    })
    return { items, next: str(answer.nextPageToken) || undefined }
  })

/** DriveClient.downloadContent, as base64 text so it crosses to the page. */
async function download(values: Values, keep: (next: Values) => void, file: string) {
  const answer = await call(values, keep, url(hosts.api(), `drive/v3/files/${encodeURIComponent(file)}`, { alt: 'media', supportsAllDrives: true }))
  return answer.body.toString('base64')
}

/** The Gmail calls the mail writes use. */
export const gmail = {
  /** The labels a message has now. */
  labels: async (values: Values, keep: (next: Values) => void, id: string): Promise<string[]> => {
    const answer = object((await call(values, keep, `${hosts.gmail()}/messages/${encodeURIComponent(id)}?format=minimal`)).json())
    return Array.isArray(answer.labelIds) ? answer.labelIds.map(String) : []
  },
  modify: async (values: Values, keep: (next: Values) => void, id: string, add: string[], remove: string[]) => {
    const body: Record<string, string[]> = {}
    if (add.length) body.addLabelIds = add
    if (remove.length) body.removeLabelIds = remove
    await call(values, keep, `${hosts.gmail()}/messages/${encodeURIComponent(id)}/modify`, { method: 'POST', json: body })
  },
  trash: async (values: Values, keep: (next: Values) => void, id: string) => {
    await call(values, keep, `${hosts.gmail()}/messages/${encodeURIComponent(id)}/trash`, { method: 'POST' })
  },
  remove: async (values: Values, keep: (next: Values) => void, id: string) => {
    await call(values, keep, `${hosts.gmail()}/messages/${encodeURIComponent(id)}`, { method: 'DELETE' })
  },
  /** GmailClient.downloadAttachment: the bytes of one attachment of a message. */
  attachment: async (values: Values, keep: (next: Values) => void, id: string, attachment: string): Promise<Buffer> => {
    const answer = object((await call(values, keep, `${hosts.gmail()}/messages/${encodeURIComponent(id)}/attachments/${encodeURIComponent(attachment)}`)).json())
    return Buffer.from(str(answer.data) ?? '', 'base64url')
  },
  /** A draft in the account: the raw message, base64url. */
  draft: async (values: Values, keep: (next: Values) => void, raw: Buffer) => {
    await call(values, keep, `${hosts.gmail()}/drafts`, { method: 'POST', json: { message: { raw: raw.toString('base64url') } } })
  },
  /** GmailClient.sendMessage: the raw message, base64url, as the whole body. */
  send: async (values: Values, keep: (next: Values) => void, raw: Buffer) => {
    await call(values, keep, `${hosts.gmail()}/messages/send`, { method: 'POST', json: { raw: raw.toString('base64url') } })
  },
}

export const google: Definition = {
  id: 'google',
  fields: [{ id: 'clientId', secret: false, optional: true }, { id: 'clientSecret', secret: true, optional: true }],
  browser: true,
  ready: (values) => !!values.accessToken,
  /** ProbeClient: the grant gives an access token, userinfo names the account and the labels can be read. */
  async check(values, keep) {
    const email = await account(values, keep)
    await call(values, keep, `${hosts.gmail()}/labels`)
    return email
  },
  ops: {
    signIn: (values, _args, keep) => signIn(values, keep),
    async signOut(values) {
      if (values.refreshToken || values.accessToken) await send(hosts.revoke(), { method: 'POST', form: { token: values.refreshToken || values.accessToken }, accept: [400] })
    },
    calendars: (values, _args, keep) => calendars(values, keep),
    events: (values, [calendar, query, days], keep) => events(values, keep, calendar, query, days),
    insertEvent: (values, [event], keep) => insertEvent(values, keep, event),
    searchContacts: (values, [query], keep) => searchContacts(values, keep, query),
    contacts: (values, _args, keep) => allContacts(values, keep),
    createContact: (values, [draft], keep) => createContact(values, keep, draft),
    listFolder: (values, [folder], keep) => listFolder(values, keep, folder),
    drives: (values, _args, keep) => listDrives(values, keep),
    /** DriveFilesClient.projectFolders: the folders under the projects root google-drive.json names. */
    async projectFolders(values, _args, keep) {
      const root = driveConfig().projectsRoot
      return root ? (await listFolder(values, keep, root)).filter((entry) => entry.folder) : []
    },
    download: (values, [file], keep) => download(values, keep, file),
  },
}
