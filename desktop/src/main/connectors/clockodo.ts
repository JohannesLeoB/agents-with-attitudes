// Clockodo, as Sources/Connectors/Clockodo has it: API v2, the user and key in the X-Clockodo headers, pages counted in `paging.count_pages`.
import type { ClockodoChoice, ClockodoChoices, ClockodoEntry } from '../../shared/connector_record'
import { refuse } from './failure'
import { num, object, send, str, url, type Call, type Query } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const base = () => 'https://my.clockodo.com/api/v2'
const application = 'alfa_os'

/** Format.isoString: whole seconds, UTC. */
const stamp = (date: Date) => date.toISOString().replace(/\.\d+Z$/, 'Z')

async function call(values: Values, path: string, options: Call = {}) {
  if (!values.email || !values.key) return refuse('connector.fail.notSet')
  return send(url(base(), path, options.query), {
    ...options,
    query: undefined,
    headers: {
      'X-ClockodoApiUser': values.email,
      'X-ClockodoApiKey': values.key,
      'X-Clockodo-External-Application': `${application};${values.email}`,
    },
  })
}

/** ClockodoClient.all: page after page until the last. The items are under `data` or the named key. */
async function all(values: Values, path: string, key: string, query: (page: number) => Query = (page) => ({ page })): Promise<Record<string, unknown>[]> {
  const items: Record<string, unknown>[] = []
  for (let page = 1; ; page++) {
    const root = object((await call(values, path, { query: query(page) })).json())
    const rows = Array.isArray(root.data) ? root.data : Array.isArray(root[key]) ? root[key] : []
    items.push(...(rows as unknown[]).map(object))
    const pages = num(object(root.paging ?? {}).count_pages) ?? 1
    if (page >= pages) return items
  }
}

const entryQuery = (since: Date, until: Date, user: number | undefined, page: number): Query => ({
  time_since: stamp(since),
  time_until: stamp(until),
  page,
  ...(user !== undefined ? { 'filter[users_id]': user } : {}),
})

const userOf = (values: Values) => (values.user ? Number(values.user) : undefined)

function entry(row: Record<string, unknown>): ClockodoEntry {
  return {
    id: num(row.id) ?? refuse('connector.fail.shape'),
    customer: num(row.customers_id) ?? refuse('connector.fail.shape'),
    project: num(row.projects_id),
    service: num(row.services_id) ?? refuse('connector.fail.shape'),
    text: str(row.text) ?? '',
    start: str(row.time_since) ?? new Date(0).toISOString(),
    seconds: num(row.duration) ?? 0,
    billable: (num(row.billable) ?? 1) >= 1,
  }
}

/** The entries of one project from the beginning of time until now, as ClockodoClient.seconds(inProject:) reads them. */
const entriesIn = async (values: Values, project: number) =>
  (await all(values, 'entries', 'entries', (page) => ({ ...entryQuery(new Date(0), new Date(), undefined, page), 'filter[projects_id]': project }))).map(entry)

const active = (rows: Record<string, unknown>[], customers = false): ClockodoChoice[] =>
  rows
    .filter((row) => row.active !== false)
    .map((row) => ({ id: num(row.id) ?? refuse('connector.fail.shape'), name: str(row.name) ?? '', ...(customers ? { customer: num(row.customers_id) } : {}) }))

async function choices(values: Values): Promise<ClockodoChoices> {
  const [customers, projects, services] = await Promise.all([all(values, 'customers', 'customers'), all(values, 'projects', 'projects'), all(values, 'services', 'services')])
  return { customers: active(customers), projects: active(projects, true), services: active(services) }
}

export const clockodo: Definition = {
  id: 'clockodo',
  fields: [{ id: 'email', secret: false }, { id: 'key', secret: true }, { id: 'user', secret: false, optional: true }],
  keychain: ['email', 'key', 'user'],
  /** ClockodoCheck: today's entries can be read. A user id that is no number is refused as the field. */
  async check(values) {
    if (values.user && !Number.isInteger(Number(values.user))) return refuse('connector.fail.field', 'user')
    const start = new Date()
    start.setHours(0, 0, 0, 0)
    await call(values, 'entries', { query: entryQuery(start, new Date(), userOf(values), 1) })
    return values.email
  },
  ops: {
    choices: (values) => choices(values),
    entries: (values, [project]) => entriesIn(values, project),
    /** The seconds booked on a project, all time. */
    async seconds(values, [project]) {
      return (await entriesIn(values, project)).reduce((sum, row) => sum + row.seconds, 0)
    },
    /** ClockodoClient.createEntry: the customer is the project's. Answers the new entry's id. */
    async book(values, [booking]: [{ project?: number; customer?: number; service: number; start: string; end: string; text?: string; billable: boolean }]) {
      // The customer is the project's; an entry that had no project is booked for the customer it had.
      const customer = booking.customer ?? (await choices(values)).projects.find((project) => project.id === booking.project)?.customer
      if (customer === undefined) return refuse('connector.fail.unknown', String(booking.project))
      const body: Record<string, unknown> = {
        customers_id: customer,
        services_id: booking.service,
        billable: booking.billable ? 1 : 0,
        time_since: stamp(new Date(booking.start)),
        time_until: stamp(new Date(booking.end)),
      }
      if (booking.project !== undefined) body.projects_id = booking.project
      if (booking.text?.trim()) body.text = booking.text
      const created = object(object((await call(values, 'entries', { method: 'POST', json: body })).json()).entry)
      return str(created.id) ?? refuse('connector.fail.shape')
    },
    /** The clock that is running, or null (GET /clock). */
    async clock(values) {
      const running = object((await call(values, 'clock')).json()).running
      if (!running || typeof running !== 'object') return null
      const entry = running as Record<string, unknown>
      return {
        id: num(entry.id) ?? refuse('connector.fail.shape'), customer: num(entry.customers_id), project: num(entry.projects_id), service: num(entry.services_id),
        text: str(entry.text) ?? '', since: str(entry.time_since) ?? new Date().toISOString(), billable: (num(entry.billable) ?? 1) >= 1,
      }
    },
    /** Starts the clock on a project and service (POST /clock); the customer is the project's. */
    async clockStart(values, [start]: [{ project: number; service: number; text?: string; billable: boolean }]) {
      const customer = (await choices(values)).projects.find((project) => project.id === start.project)?.customer
      if (customer === undefined) return refuse('connector.fail.unknown', String(start.project))
      const body: Record<string, unknown> = { customers_id: customer, projects_id: start.project, services_id: start.service, billable: start.billable ? 1 : 0 }
      if (start.text?.trim()) body.text = start.text
      const running = object(object((await call(values, 'clock', { method: 'POST', json: body })).json()).running)
      return num(running.id) ?? refuse('connector.fail.shape')
    },
    /** Stops the running clock (DELETE /clock/<id>); what it timed becomes an entry. */
    async clockStop(values, [id]) {
      await call(values, 'clock/' + encodeURIComponent(String(id)), { method: 'DELETE' })
      return true
    },
    async remove(values, [id]) {
      await call(values, 'entries/' + encodeURIComponent(String(id)), { method: 'DELETE' })
      return true
    },
    /** ClockodoClient.report: the user's entries of today, this week (Monday on) or this month. */
    async report(values, [period]: ['today' | 'week' | 'month']) {
      const now = new Date()
      const since = new Date(now)
      since.setHours(0, 0, 0, 0)
      if (period === 'week') since.setDate(since.getDate() - ((since.getDay() + 6) % 7))
      if (period === 'month') since.setDate(1)
      const [known, rows] = await Promise.all([choices(values), all(values, 'entries', 'entries', (page) => entryQuery(since, now, userOf(values), page))])
      return rows
        .map(entry)
        .sort((a, b) => b.start.localeCompare(a.start))
        .map((row) => ({
          ...row,
          customerName: known.customers.find((customer) => customer.id === row.customer)?.name ?? String(row.customer),
          projectName: known.projects.find((project) => project.id === row.project)?.name ?? '',
          serviceName: known.services.find((service) => service.id === row.service)?.name ?? String(row.service),
        }))
    },
  },
}

