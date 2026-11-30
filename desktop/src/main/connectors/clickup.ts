// ClickUp, as Sources/Connectors/ClickUp has it: the same endpoints, fields and paging. The token goes in the Authorization header as it is.
import type { ClickUpList, ClickUpMember, ClickUpStatus, ClickUpTask } from '../../shared/connector_record'
import { refuse } from './failure'
import { endpoint, list, num, object, send, str, url, type Call } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const base = () => endpoint('clickup', 'https://api.clickup.com/api/v2')
const pageSize = 100
/** ClickUpResponseParser.milestoneItem: the custom task type that marks a milestone. */
const milestoneItem = 1

async function call(values: Values, path: string[], options: Call = {}) {
  if (!values.token) return refuse('connector.fail.notSet')
  const encoded = path.map((part) => encodeURIComponent(part)).join('/')
  return send(url(base(), encoded, options.query), { ...options, query: undefined, headers: { Authorization: values.token } })
}

const named = (value: unknown) => {
  const entry = object(value)
  return { id: str(entry.id) ?? refuse('connector.fail.shape'), name: str(entry.name) ?? '' }
}

function task(value: unknown): ClickUpTask {
  const entry = object(value)
  const due = str(entry.due_date)
  const priority = entry.priority && typeof entry.priority === 'object' ? str((entry.priority as Record<string, unknown>).priority) : undefined
  const assignees = Array.isArray(entry.assignees) ? entry.assignees : []
  const first = assignees[0] && typeof assignees[0] === 'object' ? str((assignees[0] as Record<string, unknown>).username) : undefined
  const status = entry.status && typeof entry.status === 'object' ? str((entry.status as Record<string, unknown>).status) : undefined
  return {
    id: str(entry.id) ?? refuse('connector.fail.shape'),
    name: str(entry.name) ?? refuse('connector.fail.shape'),
    status: status ?? '',
    statusType: entry.status && typeof entry.status === 'object' ? (str((entry.status as Record<string, unknown>).type) ?? '') : '',
    due: due !== undefined && Number.isFinite(Number(due)) ? Number(due) : undefined,
    assignee: first,
    urgent: priority?.toLowerCase() === 'urgent',
    url: str(entry.url),
    milestone: num(entry.custom_item_id) === milestoneItem,
  }
}

/** ClickUpClient.tasks: pages of 100 until a page is short. */
async function tasks(values: Values, listId: string, includeClosed = false): Promise<ClickUpTask[]> {
  const all: ClickUpTask[] = []
  for (let page = 0; ; page++) {
    const answer = await call(values, ['list', listId, 'task'], { query: { archived: false, include_closed: includeClosed, subtasks: false, page } })
    const batch = list(object(answer.json()).tasks).map(task)
    all.push(...batch)
    if (batch.length < pageSize) return all
  }
}

/** ClickUpClient.lists: every list of every space of every team, in folders or without. */
async function lists(values: Values): Promise<ClickUpList[]> {
  const found: ClickUpList[] = []
  const archived = { archived: false }
  const join = (...parts: string[]) => parts.filter(Boolean).join(' · ')
  for (const team of list(object((await call(values, ['team'])).json()).teams).map(named)) {
    for (const space of list(object((await call(values, ['team', team.id, 'space'], { query: archived })).json()).spaces).map(named)) {
      const place = join(team.name, space.name)
      for (const folder of list(object((await call(values, ['space', space.id, 'folder'], { query: archived })).json()).folders)) {
        const entry = object(folder)
        for (const inside of list(entry.lists).map(named)) found.push({ ...inside, place: join(place, str(entry.name) ?? '') })
      }
      for (const loose of list(object((await call(values, ['space', space.id, 'list'], { query: archived })).json()).lists).map(named)) found.push({ ...loose, place })
    }
  }
  return found
}

async function statuses(values: Values, listId: string): Promise<ClickUpStatus[]> {
  const entries = list(object((await call(values, ['list', listId])).json()).statuses).map((value) => {
    const entry = object(value)
    return { status: str(entry.status) ?? refuse('connector.fail.shape'), type: str(entry.type) ?? '', order: num(entry.orderindex) ?? refuse('connector.fail.shape') }
  })
  return entries.sort((a, b) => a.order - b.order).map(({ status, type }) => ({ status, type }))
}

async function members(values: Values, listId: string): Promise<ClickUpMember[]> {
  return list(object((await call(values, ['list', listId, 'member'])).json()).members).map((value) => {
    const entry = object(value)
    return { id: str(entry.id) ?? refuse('connector.fail.shape'), username: str(entry.username) ?? '' }
  })
}

const priorities: Record<string, number> = { urgent: 1, high: 2, normal: 3, low: 4 }

export const clickup: Definition = {
  id: 'clickup',
  fields: [{ id: 'token', secret: true }],
  keychain: ['token'],
  /** ClickUpCheck: the user the token belongs to. */
  async check(values) {
    const user = object(object((await call(values, ['user'])).json()).user)
    return str(user.username)
  },
  ops: {
    tasks: (values, [listId, includeClosed]) => tasks(values, listId, includeClosed),
    lists: (values) => lists(values),
    statuses: (values, [listId]) => statuses(values, listId),
    members: (values, [listId]) => members(values, listId),
    /** Creates a task, or a milestone (ClickUp's custom task type 1), with a due date when given; answers its id. */
    async createTask(values, [listId, name, content, due, milestone]: [string, string, string | undefined, number | undefined, boolean | undefined]) {
      const body: Record<string, unknown> = { name }
      if (content) body.content = content
      if (milestone) body.custom_item_id = milestoneItem
      if (due !== undefined) body.due_date = due
      return str(object((await call(values, ['list', listId, 'task'], { method: 'POST', json: body })).json()).id) ?? refuse('connector.fail.shape')
    },
    /** Deletes a task or a milestone. */
    async deleteTask(values, [taskId]) {
      await call(values, ['task', taskId], { method: 'DELETE' })
      return true
    },
    async setStatus(values, [taskId, status]) {
      await call(values, ['task', taskId], { method: 'PUT', json: { status } })
      return true
    },
    /** ClickUpClient.updateTask: only what is given; `due` is epoch milliseconds, null takes the date away. */
    async updateTask(values, [taskId, change]: [string, { name?: string; due?: number | null; priority?: string }]) {
      const body: Record<string, unknown> = {}
      if (change.name) body.name = change.name
      if (change.due !== undefined) body.due_date = change.due
      if (change.priority) body.priority = priorities[change.priority]
      if (Object.keys(body).length) await call(values, ['task', taskId], { method: 'PUT', json: body })
      return true
    },
    async assign(values, [taskId, memberId]) {
      const member = Number(memberId)
      if (!Number.isInteger(member)) return refuse('connector.fail.shape')
      await call(values, ['task', taskId], { method: 'PUT', json: { assignees: { add: [member], rem: [] } } })
      return true
    },
  },
}
