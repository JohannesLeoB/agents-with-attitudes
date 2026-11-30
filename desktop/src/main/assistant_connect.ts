// The connected services as the assistant's tools: mail writes (send with the hold-and-undo path, move, flag), ClickUp, Clockodo, Google calendar and
// contacts, sevDesk offers and Airtable. Every call is the connector's own (src/main/connectors): the assistant adds no second path. A service is offered only
// while its connection is set up and answered its last check.
import { undoSeconds } from '../shared/basics'
import type { ConnectorReply } from '../shared/connector_record'
import type { SourceRef } from '../shared/assistant_record'
import { changing } from './assistant_changes'
import { foreign, object, text, whole, SaidError, type Context, type Outcome, type Tool } from './assistant_tools'
import * as mailbox from './connectors/mailbox'
import * as registry from './connectors/registry'
import * as mail from './mail'
import * as settings from './settings'

/** One call of a connection; a refusal of the connector ends the tool as a sentence (the connector's own text key). */
async function run<T>(id: string, op: string, ...args: unknown[]): Promise<T> {
  const answer = (await registry.call(id, op, args)) as ConnectorReply<T>
  if ('error' in answer) throw new SaidError(answer.error)
  return answer.value
}

const ms = (iso: string | undefined) => (iso ? Date.parse(iso) : undefined)
const failed = (reason: string, key: string, ...args: string[]): Outcome => ({ text: reason, error: true, said: { key, args } })
const dateOf = (iso: string) => (Number.isFinite(Date.parse(iso)) ? undefined : failed(`Not a date or time: ${iso}`, 'assistant.fail.badDate', iso))

/** Wraps a read so that a connector's refusal becomes the tool's failed result. */
const reading = async (work: () => Promise<Outcome>): Promise<Outcome> => {
  try { return await work() } catch (error) {
    if (error instanceof SaidError) return { text: error.message, error: true, said: error.said }
    throw error
  }
}

const service = (label: string): SourceRef => ({ kind: 'web', label })
const lines = (rows: string[]) => rows.join('\n') || 'Nothing.'

// ---------------------------------------------------------------------------------------------------------------------------------- mail

/** The account a tool names; with none named the first. An id that is none of the accounts is no account: the reason says which ones there are. */
const accountOf = (id: string | undefined) => {
  const all = mail.accounts().accounts
  if (id === undefined || id === '') return { account: all[0] }
  const found = all.find((account) => account.id === id)
  return found ? { account: found } : { account: undefined, unknown: `Unknown mail account "${id}". Accounts: ${all.map((account) => account.id).join(', ') || 'none'}.` }
}
const holdSeconds = () => {
  const stored = settings.read(['settings.mail.undoSend'])['settings.mail.undoSend']
  return typeof stored === 'string' ? undoSeconds(stored) : 10
}
const accountSchema = text('Mail account id from list_mail_accounts; the first when left out')

const mailTools: Tool[] = [
  {
    name: 'list_mail_accounts', kind: 'read', subject: () => '',
    description: 'List the mail accounts and their folders (ids), which send_mail, move_mail and flag_mail take.',
    schema: object({}),
    async run() {
      return { text: lines(mail.accounts().accounts.map((account) => `${account.id}: ${account.account}\n${mail.folders(account.id).map((folder) => `  ${folder.id} (${folder.role}) ${folder.name}`).join('\n')}`)) }
    },
  },
  {
    name: 'send_mail', kind: 'write', subject: (input) => input.subject,
    description: 'Send a mail from a connected account. It is held for the undo-send time of the settings, so the user can take it back from its card; without a hold it goes at once.',
    schema: object({ account: accountSchema, to: text('Recipient address(es), comma separated'), cc: { type: 'string' }, bcc: { type: 'string' }, subject: text('Subject'), body: text('Plain text body') }, ['to', 'subject', 'body']),
    async run(input, context) {
      const { account, unknown } = accountOf(input.account)
      if (!account) return failed(unknown ?? 'No mail account.', 'assistant.fail.noAccount')
      const rows = [{ label: 'from', value: account.account }, { label: 'to', value: input.to }, ...(input.cc ? [{ label: 'cc', value: input.cc }] : []), ...(input.bcc ? [{ label: 'bcc', value: input.bcc }] : []), { label: 'subject', value: input.subject }, { label: 'text', value: input.body }]
      return changing(context, { tool: 'send_mail', title: input.subject, rows }, async () => {
        const delay = holdSeconds()
        const card = context.id()
        const sent = await mailbox.send(account.id, { from: account.account, to: input.to, cc: input.cc, bcc: input.bcc, subject: input.subject, text: input.body, attachments: [] }, delay, (failure) => {
          // A held mail that then fails to go says so on its card.
          if (failure) context.emit({ type: 'card', id: card, tool: 'send_mail', title: input.subject, rows, state: 'failed', result: failure })
        })
        const held = sent.held
        // Stopping the turn takes back a mail that is still in its hold.
        if (held) context.signal.addEventListener('abort', () => void mailbox.unsend(held), { once: true })
        return {
          said: held ? { key: 'assistant.done.send_mail.held', args: [input.to, String(delay)] } : { key: 'assistant.done.send_mail', args: [input.to] },
          text: held ? `Mail to ${input.to} is held for ${delay} s and then sent` : `Mail to ${input.to} sent`,
          undo: held ? async () => {
            if (!mailbox.unsend(held)) throw new SaidError({ key: 'assistant.fail.alreadySent', args: [] })
            return { key: 'assistant.undone.send_mail', args: [input.to] }
          } : undefined,
        }
      })
    },
  },
  {
    name: 'move_mail', kind: 'write', subject: (input) => input.id,
    description: 'Move a mail to another folder of its account.',
    schema: object({ account: accountSchema, folder: text('Folder id the mail is in'), id: text('Mail id'), to: text('Folder id to move it to') }, ['folder', 'id', 'to']),
    async run(input, context) {
      const { account, unknown } = accountOf(input.account)
      if (!account) return failed(unknown ?? 'No mail account.', 'assistant.fail.noAccount')
      if (input.folder === input.to) return failed('The mail is already there.', 'assistant.fail.sameFolder')
      return changing(context, { tool: 'move_mail', title: input.id, rows: [{ label: 'folder', value: `${input.folder} → ${input.to}` }] }, async () => {
        const moved = await mailbox.change(account.id, input.folder, input.id, { folder: input.to })
        return {
          said: { key: 'assistant.done.move_mail', args: [input.to] }, text: `Mail moved to ${input.to}`,
          undo: async () => { await mailbox.change(account.id, input.to, moved.id, moved.labels ? { restoreLabels: moved.labels } : { folder: input.folder }); return { key: 'assistant.undone.move_mail', args: [input.folder] } },
        }
      })
    },
  },
  {
    name: 'flag_mail', kind: 'write', subject: (input) => input.id,
    description: 'Mark a mail read or unread, flagged or not.',
    schema: object({ account: accountSchema, folder: text('Folder id the mail is in'), id: text('Mail id'), seen: { type: 'boolean' }, flagged: { type: 'boolean' } }, ['folder', 'id']),
    async run(input, context) {
      const { account, unknown } = accountOf(input.account)
      if (!account) return failed(unknown ?? 'No mail account.', 'assistant.fail.noAccount')
      const change = { ...(input.seen !== undefined ? { seen: input.seen } : {}), ...(input.flagged !== undefined ? { flagged: input.flagged } : {}) }
      if (!Object.keys(change).length) return failed('Give seen or flagged.', 'assistant.fail.noFlag')
      const rows = Object.entries(change).map(([label, value]) => ({ label, value: value ? 'yes' : 'no' }))
      return changing(context, { tool: 'flag_mail', title: input.id, rows }, async () => {
        await mailbox.change(account.id, input.folder, input.id, change)
        const back = Object.fromEntries(Object.entries(change).map(([key, value]) => [key, !value]))
        return { said: { key: 'assistant.done.flag_mail', args: [] }, text: 'Mail marked', undo: async () => { await mailbox.change(account.id, input.folder, input.id, back); return { key: 'assistant.undone.flag_mail', args: [] } } }
      })
    },
  },
]

// ---------------------------------------------------------------------------------------------------------------------------------- ClickUp

type Task = { id: string; name: string; status: string; due?: number; assignee?: string; url?: string }
const clickupTools: Tool[] = [
  {
    name: 'list_tasks', kind: 'read', subject: (input) => input.list ?? '',
    description: 'ClickUp: without `list` the lists (id, name, place); with a list its open tasks and the statuses it knows.',
    schema: object({ list: text('List id'), closed: { type: 'boolean', description: 'Include closed tasks' } }),
    async run(input) {
      return reading(async () => {
        if (!input.list) return { text: foreign('clickup', lines((await run<{ id: string; name: string; place: string }[]>('clickup', 'lists')).map((entry) => `[${entry.id}] ${entry.name} (${entry.place})`))), sources: [service('ClickUp')] }
        const [found, states] = await Promise.all([run<Task[]>('clickup', 'tasks', input.list, !!input.closed), run<string[]>('clickup', 'statuses', input.list)])
        return { text: foreign('clickup', [`Statuses: ${states.join(', ')}`, ...found.map((task) => `[${task.id}] ${task.name} | ${task.status}${task.due ? ' | due ' + new Date(task.due).toISOString().slice(0, 10) : ''}${task.assignee ? ' | ' + task.assignee : ''}`)].join('\n')), sources: [{ kind: 'web', label: 'ClickUp', url: found[0]?.url }] }
      })
    },
  },
  {
    name: 'create_task', kind: 'write', subject: (input) => input.name,
    description: 'ClickUp: create a task in a list, optionally with text and a due date.',
    schema: object({ list: text('List id from list_tasks'), name: text('Task name'), content: text('Description'), due: text('Due date, ISO 8601') }, ['list', 'name']),
    async run(input, context) {
      const bad = input.due ? dateOf(input.due) : undefined
      if (bad) return bad
      return changing(context, { tool: 'create_task', title: input.name, rows: [{ label: 'name', value: input.name }, ...(input.due ? [{ label: 'due', value: input.due.slice(0, 10) }] : [])] }, async () => {
        const id = await run<string>('clickup', 'createTask', input.list, input.name, input.content, ms(input.due))
        return { said: { key: 'assistant.done.create_task', args: [input.name] }, text: `Task ${id} created`, sources: [service('ClickUp')] }
      })
    },
  },
  {
    name: 'change_task', kind: 'write', subject: (input) => input.task,
    description: 'ClickUp: change a task\'s name, due date (null takes it away) or priority (urgent, high, normal, low), or its status.',
    schema: object({ task: text('Task id'), name: { type: 'string' }, due: { description: 'ISO 8601 date, or null for none' } as never, priority: { type: 'string', enum: ['urgent', 'high', 'normal', 'low'] }, status: text('A status of the task\'s list') }, ['task']),
    async run(input, context) {
      const change: Record<string, unknown> = {}
      if (input.name) change.name = input.name
      if (input.due !== undefined) change.due = input.due === null ? null : ms(String(input.due))
      if (input.priority) change.priority = input.priority
      if (!Object.keys(change).length && !input.status) return failed('Nothing to change.', 'assistant.fail.noChange')
      const rows = [...Object.entries(input).filter(([key]) => key !== 'task' && input[key] !== undefined).map(([label, value]) => ({ label, value: String(value) }))]
      return changing(context, { tool: 'change_task', title: input.task, rows }, async () => {
        if (Object.keys(change).length) await run('clickup', 'updateTask', input.task, change)
        if (input.status) await run('clickup', 'setStatus', input.task, input.status)
        return { said: { key: 'assistant.done.change_task', args: [input.task] }, text: `Task ${input.task} changed`, sources: [service('ClickUp')] }
      })
    },
  },
]

// ---------------------------------------------------------------------------------------------------------------------------------- Clockodo

const clockodoTools: Tool[] = [
  {
    name: 'list_time_choices', kind: 'read', subject: () => '',
    description: 'Clockodo: the projects and services (with ids) that book_time takes.',
    schema: object({}),
    async run() {
      return reading(async () => {
        const found = await run<{ customers: { id: number; name: string }[]; projects: { id: number; name: string; customer?: number }[]; services: { id: number; name: string }[] }>('clockodo', 'choices')
        return { text: foreign('clockodo', [`Projects:`, ...found.projects.map((entry) => `[${entry.id}] ${entry.name}`), `Services:`, ...found.services.map((entry) => `[${entry.id}] ${entry.name}`)].join('\n')), sources: [service('Clockodo')] }
      })
    },
  },
  {
    name: 'read_time_report', kind: 'read', subject: (input) => input.period,
    description: 'Clockodo: the user\'s booked times of today, this week or this month.',
    schema: object({ period: { type: 'string', enum: ['today', 'week', 'month'] } }, ['period']),
    async run(input) {
      return reading(async () => {
        const rows = await run<{ start: string; seconds: number; text: string; customerName: string; serviceName: string }[]>('clockodo', 'report', input.period)
        return { text: foreign('clockodo', lines(rows.map((row) => `${row.start.slice(0, 16)} ${(row.seconds / 3600).toFixed(2)} h ${row.customerName} / ${row.serviceName} ${row.text}`))), sources: [service('Clockodo')] }
      })
    },
  },
  {
    name: 'book_time', kind: 'write', subject: (input) => input.text ?? String(input.project),
    description: 'Clockodo: book time on a project with a service, from start to end. It can be taken back from its card.',
    schema: object({ project: whole('Project id from list_time_choices'), service: whole('Service id from list_time_choices'), start: text('Start, ISO 8601'), end: text('End, ISO 8601'), text: text('What was done'), billable: { type: 'boolean' } }, ['project', 'service', 'start', 'end']),
    async run(input, context) {
      const bad = dateOf(input.start) ?? dateOf(input.end)
      if (bad) return bad
      if (Date.parse(input.end) <= Date.parse(input.start)) return failed('The end is not after the start.', 'assistant.fail.badRange')
      const hours = ((Date.parse(input.end) - Date.parse(input.start)) / 3600_000).toFixed(2)
      return changing(context, { tool: 'book_time', title: input.text ?? String(input.project), rows: [{ label: 'start', value: input.start.slice(0, 16).replace('T', ' ') }, { label: 'end', value: input.end.slice(0, 16).replace('T', ' ') }, { label: 'hours', value: hours }, ...(input.text ? [{ label: 'text', value: input.text }] : [])] }, async () => {
        const id = await run<string>('clockodo', 'book', { project: input.project, service: input.service, start: input.start, end: input.end, text: input.text, billable: input.billable ?? true })
        return { said: { key: 'assistant.done.book_time', args: [hours] }, text: `Booked ${hours} h (entry ${id})`, sources: [service('Clockodo')], undo: async () => { await run('clockodo', 'remove', id); return { key: 'assistant.undone.book_time', args: [hours] } } }
      })
    },
  },
]

// ---------------------------------------------------------------------------------------------------------------------------------- Google

const googleTools: Tool[] = [
  {
    name: 'list_events', kind: 'read', subject: (input) => input.query ?? '',
    description: 'Google Calendar: the next events, optionally within some days and matching a query.',
    schema: object({ query: { type: 'string' }, days: whole('Within this many days') }),
    async run(input) {
      return reading(async () => {
        const found = await run<{ title: string; start?: string; end?: string; location?: string }[]>('google', 'events', 'primary', input.query, input.days)
        return { text: foreign('calendar', lines(found.map((entry) => `${entry.start ?? ''} - ${entry.end ?? ''} ${entry.title}${entry.location ? ' @ ' + entry.location : ''}`))), sources: [service('Google')] }
      })
    },
  },
  {
    name: 'create_event', kind: 'write', subject: (input) => input.title,
    description: 'Google Calendar: create an event in the user\'s main calendar.',
    schema: object({ title: text('Title'), start: text('Start, ISO 8601 (a date for an all-day event)'), end: text('End, ISO 8601'), allDay: { type: 'boolean' }, location: { type: 'string' }, details: { type: 'string' }, guests: { type: 'array', items: { type: 'string' } } }, ['title', 'start', 'end']),
    async run(input, context) {
      const bad = dateOf(input.start) ?? dateOf(input.end)
      if (bad) return bad
      const rows = [{ label: 'start', value: input.start.slice(0, 16).replace('T', ' ') }, { label: 'end', value: input.end.slice(0, 16).replace('T', ' ') }, ...(input.location ? [{ label: 'location', value: input.location }] : []), ...(input.guests?.length ? [{ label: 'guests', value: input.guests.join(', ') }] : [])]
      return changing(context, { tool: 'create_event', title: input.title, rows }, async () => {
        const where = await run<string | undefined>('google', 'insertEvent', { ...input, allDay: !!input.allDay })
        return { said: { key: 'assistant.done.create_event', args: [input.title] }, text: `Event created${where ? ': ' + where : ''}`, link: where, sources: [service('Google')] }
      })
    },
  },
  {
    name: 'search_contacts', kind: 'read', subject: (input) => input.query,
    description: 'Google Contacts: search by name, mail address or company.',
    schema: object({ query: text('Words') }, ['query']),
    async run(input) {
      return reading(async () => {
        const found = await run<{ name: string; email?: string; phone?: string; organization?: string }[]>('google', 'searchContacts', input.query)
        return { text: foreign('contacts', lines(found.map((entry) => [entry.name, entry.email, entry.phone, entry.organization].filter(Boolean).join(' | ')))), sources: [service('Google')] }
      })
    },
  },
  {
    name: 'create_contact', kind: 'write', subject: (input) => input.givenName,
    description: 'Google Contacts: create a contact.',
    schema: object({ givenName: text('First name'), familyName: { type: 'string' }, email: { type: 'string' }, phone: { type: 'string' }, organization: { type: 'string' } }, ['givenName']),
    async run(input, context) {
      const name = [input.givenName, input.familyName].filter(Boolean).join(' ')
      const rows = [{ label: 'name', value: name }, ...(input.email ? [{ label: 'email', value: input.email }] : []), ...(input.phone ? [{ label: 'phone', value: input.phone }] : []), ...(input.organization ? [{ label: 'organization', value: input.organization }] : [])]
      return changing(context, { tool: 'create_contact', title: name, rows }, async () => {
        await run('google', 'createContact', input)
        return { said: { key: 'assistant.done.create_contact', args: [name] }, text: `Contact ${name} created`, sources: [service('Google')] }
      })
    },
  },
]

// ---------------------------------------------------------------------------------------------------------------------------------- sevDesk and Airtable

const sevdeskTools: Tool[] = [
  {
    name: 'create_offer', kind: 'write', subject: (input) => input.title,
    description: 'sevDesk: create an offer for a customer (found by customer number or exact name) with positions of a label and a net amount.',
    schema: object({ customer: text('Customer number or name'), title: text('Offer title'), positions: { type: 'array', items: object({ label: text('Position text'), amountNet: { type: 'number', description: 'Net amount' } }, ['label', 'amountNet']) } }, ['customer', 'title', 'positions']),
    async run(input, context) {
      if (!input.positions.length) return failed('No positions.', 'assistant.fail.noPositions')
      const total = input.positions.reduce((sum: number, position: { amountNet: number }) => sum + position.amountNet, 0)
      const rows = [{ label: 'customer', value: input.customer }, ...input.positions.map((position: { label: string; amountNet: number }) => ({ label: `raw:${position.label}`, value: position.amountNet.toFixed(2) })), { label: 'net', value: total.toFixed(2) }]
      return changing(context, { tool: 'create_offer', title: input.title, rows }, async () => {
        const said = await run<string>('sevdesk', 'saveOffer', { customer: input.customer, title: input.title, positions: input.positions })
        return { said: { key: 'assistant.done.create_offer', args: [input.customer, input.title] }, text: said, sources: [service('sevDesk')] }
      })
    },
  },
]

const airtableTools: Tool[] = [
  {
    name: 'read_airtable', kind: 'read', subject: (input) => input.table ?? '',
    description: 'Airtable: without `table` the configured bases; with a base and a table its records, optionally filtered by a formula.',
    schema: object({ base: text('Base id from the first call'), table: text('Table name or id'), formula: text('Airtable filter formula'), offset: whole('Skip this many records') }),
    async run(input) {
      return reading(async () => {
        if (!input.table) return { text: foreign('airtable', lines((await run<{ key: string; id: string; name: string }[]>('airtable', 'configured')).map((entry) => `[${entry.id}] ${entry.key} ${entry.name}`))), sources: [service('Airtable')] }
        const found = await run<{ id: string; fields: Record<string, unknown> }[]>('airtable', 'records', input.base, input.table, input.formula)
        const page = found.slice(input.offset ?? 0, (input.offset ?? 0) + 60)
        const more = found.length - (input.offset ?? 0) - page.length
        return { text: foreign('airtable', [`${found.length} records.`, ...page.map((entry) => `${entry.id} ${JSON.stringify(entry.fields)}`), more > 0 ? `${more} more: call again with offset ${(input.offset ?? 0) + page.length}.` : ''].filter(Boolean).join('\n')), sources: [service('Airtable')] }
      })
    },
  },
]

/** The tools of the services that are connected now, in a fixed order. */
export async function connectorTools(): Promise<Tool[]> {
  const connected = registry.connected()
  const has = (id: string) => connected.includes(id)
  const found: Tool[] = []
  if (has('google') || has('microsoft') || connected.some((id) => id.startsWith('mail:'))) found.push(...mailTools)
  if (has('clickup')) found.push(...clickupTools)
  if (has('clockodo')) found.push(...clockodoTools)
  if (has('google')) found.push(...googleTools)
  if (has('sevdesk')) found.push(...sevdeskTools)
  if (has('airtable')) found.push(...airtableTools)
  return found
}

export type { Context }
