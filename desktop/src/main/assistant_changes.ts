// The tools that change something, each acting at once and leaving a card as its record; with Settings > Assistent "Vor Änderungen fragen" on, the card comes first and waits
// for the yes. A change that changes nothing is no change: its card says so and nothing is written. Four kinds: the changes to the app and to GitHub, what the user can do in
// the app (open an area, edit a work, make a project, settings), the connected services (mail writes, ClickUp, Clockodo, Google, sevDesk, Airtable: every call is the
// connector's own, a service is offered only while its connection answered its last check) and the tools of the MCP servers the user connected.
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { getDefaultEnvironment, StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import { shell } from 'electron'
import { createHash } from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import type { Block, CardRow, Checked, McpServer, Said, SourceRef } from '../shared/assistant_record'
import { undoSeconds } from '../shared/basics'
import type { ConnectorReply } from '../shared/connector_record'
import { counts, lineDiff } from '../shared/diff'
import { emptyFacts } from '../shared/project_facts'
import { createComment, createIssue, diffOf, type Edit, insideRepository, issueBlock, keptFile, openPullRequest, pullBlock, readKey } from './assistant_services'
import { type Context, failure, type Field, find, foreign, link, needToken, noToken, object, type Outcome, projectSource, refusal, repoSchema, repositoryOf, roleField, rulesOf, SaidError, saidOf, say, type Schema, type StashItem, stashSource, text, titleOf, type Tool, whole } from './assistant_tools'
import * as mailbox from './connectors/mailbox'
import * as registry from './connectors/registry'
import * as mail from './mail'
import * as projects from './projects'
import { message } from './settings'
import * as settings from './settings'
import { hasTable, open, support } from './sqlite'
import * as stash from './stash'

// ======== Changes of the app and of GitHub ========

// The tools that change something in the app or in GitHub. Each acts at once and leaves a card as its record; with Settings > Assistent "Vor Änderungen
// fragen" on, the card comes first and waits for the yes. A change that changes nothing is no change: its card says so and nothing is written.
// What a card says (its sentence, the reason of a failure) is a text key of Resources; what the model is told stays plain English.

type Card = Extract<Block, { type: 'card' }>
type Applied = { said: Said; text: string; link?: string; blocks?: Block[]; sources?: SourceRef[]; undo?: () => Promise<Said> }

/** Makes the change and leaves the card as its record. `apply` runs at once; it waits for the yes when the user's setting asks first. */
export async function changing(context: Context, card: Omit<Card, 'type' | 'id' | 'state'>, apply: () => Promise<Applied>): Promise<Outcome> {
  const shown: Card = { type: 'card', id: context.id(), state: 'pending', ...card }
  if (context.grounding.ask) {
    context.emit(shown)
    if (!(await context.decide(shown))) {
      context.emit({ ...shown, state: 'declined' })
      return { text: 'The user declined this change. Nothing was changed.' }
    }
  }
  try {
    const done = await apply()
    if (done.undo) context.undoWith(shown.id, done.undo)
    context.emit({ ...shown, state: 'confirmed', result: done.said, link: done.link, undo: !!done.undo })
    done.blocks?.forEach(context.emit)
    return { text: `Done: ${done.text}`, sources: done.sources }
  } catch (error) {
    const reason = saidOf(error)
    context.emit({ ...shown, state: 'failed', result: reason })
    return { text: `It failed: ${String((error as Error).message ?? error)}`, error: true, said: reason }
  }
}

/** A change that changes nothing: the card says so, nothing is written, and the model is told. */
export function unchanged(context: Context, card: Omit<Card, 'type' | 'id' | 'state'>): Outcome {
  context.emit({ type: 'card', id: context.id(), state: 'unchanged', result: { key: 'assistant.nochange', args: [] }, ...card })
  return { text: 'Nothing differs from what is already there, so nothing was changed.' }
}

const yesNo = (value: unknown) => (typeof value === 'boolean' ? (value ? 'yes' : 'no') : String(value ?? '-'))
const same = (a: unknown, b: unknown) => String(a ?? '') === String(b ?? '')
const arrow = (from: unknown, to: unknown) => `${yesNo(from)} → ${yesNo(to)}`
const bad = (reason: string, key: string, ...args: string[]): Outcome => ({ text: reason, error: true, said: { key, args } })
const who = (context: Context) => say('assistant.desktop.who', context.grounding.language, context.grounding.profile.name || 'alfa_os')

export const writes: Tool[] = [
  {
    name: 'change_stock', kind: 'write', subject: (input) => `${input.dataset} #${input.position}`,
    description: 'Change the quantity of one Stash entry. Give either the new count (`target`) or the difference (`delta`). It is booked in the stock history.',
    schema: object({ dataset: text('Dataset id'), position: whole('The number after # in a search hit'), target: { type: 'number', description: 'The new count' }, delta: { type: 'number', description: 'Add (positive) or take (negative)' }, reason: { type: 'string', enum: ['correction', 'project', 'purchase', 'loss', 'return'], description: 'Why' } }, ['dataset', 'position']),
    async run(input, context) {
      const { fields, items } = stash.items(input.dataset) as { fields: Field[]; items: StashItem[] }
      const item = items.find((entry) => entry.id === String(input.position))
      const quantity = roleField(fields, 'quantity')
      if (!item || !quantity) return bad(`No entry #${input.position} with a quantity in ${input.dataset}.`, 'assistant.fail.noItem', String(input.position))
      const now = typeof item.values[quantity.id] === 'number' ? (item.values[quantity.id] as number) : 0
      const target = input.target ?? (input.delta !== undefined ? Math.round((now + input.delta) * 1e9) / 1e9 : undefined)
      if (target === undefined) return bad('Give either target or delta.', 'assistant.fail.needTarget')
      const name = titleOf(fields, item)
      const rows: CardRow[] = [{ label: 'item', value: name }, { label: 'quantity', value: arrow(now, target) }, ...(input.reason ? [{ label: 'reason', value: input.reason }] : [])]
      if (target === now) return unchanged(context, { tool: 'change_stock', title: name, rows })
      return changing(context, { tool: 'change_stock', title: name, rows }, async () => {
        const by = who(context)
        refusal(stash.setQuantity(input.dataset, Number(item.id), target, by, '', input.reason ?? 'correction'))
        return {
          said: { key: 'assistant.done.change_stock', args: [name, String(now), String(target)] }, text: `${name}: ${now} -> ${target}`, sources: [stashSource(input.dataset, item, fields)],
          undo: async () => {
            refusal(stash.undoStock(input.dataset, Number(item.id), by, message('stash.history.undo'), message('stash.history.undoOf', '{1}')))
            return { key: 'assistant.undone.change_stock', args: [name, String(target), String(now)] }
          },
        }
      })
    },
  },
  {
    name: 'change_project', kind: 'write', subject: (input) => input.id,
    description: 'Change a project\'s facts: title, customer, phase, kind, note, favorite, archived, or values of its `fields`. Only what is given and differs changes.',
    schema: object({ id: text('Project id from search_projects'), title: { type: 'string' }, customer: { type: 'string' }, phase: { type: 'string' }, kind: { type: 'string' }, note: { type: 'string' }, favorite: { type: 'boolean' }, archived: { type: 'boolean' }, fields: { type: 'object', description: 'Field id to new value' } }, ['id']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return bad('The project rules were not handed over.', 'assistant.fail.noRules')
      const project = projects.list(rules).projects.find((entry) => entry.id === input.id)
      if (!project) return bad(`No project ${input.id}.`, 'assistant.fail.noProject', String(input.id))
      const next = { ...project.facts, fields: { ...project.facts.fields } } as any
      const rows: CardRow[] = []
      for (const key of ['title', 'customer', 'phase', 'kind', 'note', 'favorite', 'archived'] as const)
        if (input[key] !== undefined && !same(input[key], (project.facts as any)[key])) {
          rows.push({ label: key, value: arrow((project.facts as any)[key] || '-', input[key]) })
          next[key] = input[key]
        }
      for (const [name, value] of Object.entries((input.fields ?? {}) as Record<string, unknown>))
        if (!same(value, project.facts.fields[name])) {
          rows.push({ label: `field:${name}`, value: arrow(project.facts.fields[name] ?? '-', value) })
          next.fields[name] = value
        }
      if (!rows.length) return unchanged(context, { tool: 'change_project', title: project.name, rows: [] })
      return changing(context, { tool: 'change_project', title: project.name, rows }, async () => {
        refusal(projects.write(rules, { name: project.name, lead: project.lead }, project.facts, next))
        return { said: { key: 'assistant.done.change_project', args: [project.name, String(rows.length)] }, text: `${project.name} updated`, sources: [projectSource(project)] }
      })
    },
  },
  {
    name: 'draft_mail', kind: 'write', subject: (input) => input.subject,
    description: 'Write a mail draft that opens in the user\'s mail program, which the user reads and sends. Use send_mail instead to send from a connected account.',
    schema: object({ to: text('Recipient address(es), comma separated'), cc: { type: 'string' }, bcc: { type: 'string' }, subject: text('Subject'), body: text('Plain text body') }, ['to', 'subject', 'body']),
    async run(input, context) {
      const rows: CardRow[] = [{ label: 'to', value: input.to }, ...(input.cc ? [{ label: 'cc', value: input.cc }] : []), ...(input.bcc ? [{ label: 'bcc', value: input.bcc }] : []), { label: 'subject', value: input.subject }, { label: 'text', value: input.body }]
      return changing(context, { tool: 'draft_mail', title: input.subject, rows }, async () => {
        const url = `mailto:${encodeURIComponent(input.to).replaceAll('%2C', ',')}?subject=${encodeURIComponent(input.subject)}&body=${encodeURIComponent(input.body)}${input.cc ? `&cc=${encodeURIComponent(input.cc)}` : ''}${input.bcc ? `&bcc=${encodeURIComponent(input.bcc)}` : ''}`
        await shell.openExternal(url)
        return { said: { key: 'assistant.done.draft_mail', args: [input.subject] }, text: `Draft "${input.subject}" opened in the mail program` }
      })
    },
  },
  {
    name: 'create_issue', kind: 'write', subject: (input) => input.title,
    description: 'Create a new GitHub issue in a configured repository.',
    schema: object({ repo: repoSchema, title: text('Title'), body: text('Body in markdown'), labels: { type: 'array', items: { type: 'string' } } }, ['title', 'body']),
    async run(input, context) {
      const where = repositoryOf(input, context)
      if ('problem' in where) return bad(where.problem, 'assistant.fail.repository', where.problem)
      const token = await needToken(context)
      if (!token) return noToken
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'title', value: input.title }, { label: 'text', value: input.body }, ...(input.labels?.length ? [{ label: 'labels', value: input.labels.join(', ') }] : [])]
      return changing(context, { tool: 'create_issue', title: input.title, rows }, async () => {
        const made = await createIssue(token, where.repo, { title: input.title, body: input.body, labels: input.labels })
        return { said: { key: 'assistant.done.create_issue', args: [String(made.number)] }, text: `Issue #${made.number} created: ${made.html_url}`, link: made.html_url, blocks: [issueBlock(where.repo, made, context.id())], sources: [link(where.repo, made.html_url, `${where.repo}#${made.number}`)] }
      })
    },
  },
  {
    name: 'create_issue_comment', kind: 'write', subject: (input) => `#${input.number}`,
    description: 'Post a comment on a GitHub issue or pull request of a configured repository.',
    schema: object({ repo: repoSchema, number: whole('Issue or pull request number'), body: text('Comment in markdown') }, ['number', 'body']),
    async run(input, context) {
      const where = repositoryOf(input, context)
      if ('problem' in where) return bad(where.problem, 'assistant.fail.repository', where.problem)
      const token = await needToken(context)
      if (!token) return noToken
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'issue', value: `#${input.number}` }, { label: 'text', value: input.body }]
      return changing(context, { tool: 'create_issue_comment', title: `#${input.number}`, rows }, async () => {
        const made = await createComment(token, where.repo, input.number, input.body)
        return { said: { key: 'assistant.done.create_issue_comment', args: [String(input.number)] }, text: `Comment posted: ${made.html_url}`, link: made.html_url, sources: [link(where.repo, made.html_url, `${where.repo}#${input.number}`)] }
      })
    },
  },
  {
    name: 'change_code', kind: 'write', subject: (input) => input.title,
    description: 'Change the code of a configured GitHub repository, as a pull request. Give each file you change with its WHOLE new content (read the file first with read_file). A new branch is made off the default branch with one commit of the edits, and a pull request is opened; the default branch itself is never pushed to. The card shows the diff.',
    schema: object({
      repo: repoSchema, title: text('Pull request title, also the commit subject'), body: text('Pull request description in markdown'), message: text('Commit message; the title when left out'),
      files: { type: 'array', items: object({ path: text('Path in the repository'), content: text('The whole new content of the file'), delete: { type: 'boolean', description: 'Delete the file' } }, ['path']) },
    }, ['title', 'body', 'files']),
    async run(input, context) {
      const where = repositoryOf(input, context)
      if ('problem' in where) return bad(where.problem, 'assistant.fail.repository', where.problem)
      const token = await needToken(context)
      if (!token) return noToken
      const edits = input.files as Edit[]
      if (!edits.length) return bad('No files given.', 'assistant.fail.noFiles')
      for (const edit of edits) {
        if (!insideRepository(edit.path)) return bad(`Not a path inside the repository: ${edit.path}`, 'assistant.fail.badPath', edit.path)
        if (!edit.delete && edit.content === undefined) return bad(`${edit.path}: give its whole content, or delete: true.`, 'assistant.fail.noContent', edit.path)
      }
      let diff
      try { diff = await diffOf(token, where.repo, edits) } catch (error) { return failure(error) }
      // Files whose new content is what is already there change nothing.
      const real = diff.filter((file) => file.before !== file.after)
      if (!real.length) return unchanged(context, { tool: 'change_code', title: input.title, rows: [{ label: 'repository', value: where.repo }] })
      const total = real.map((file) => counts(lineDiff(file.before, file.after))).reduce((sum, one) => ({ additions: sum.additions + one.additions, deletions: sum.deletions + one.deletions }), { additions: 0, deletions: 0 })
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'title', value: input.title }, { label: 'text', value: input.body }, { label: 'lines', value: `+${total.additions} −${total.deletions} · ${real.length}` }]
      const kept = new Set(real.map((file) => file.path))
      return changing(context, { tool: 'change_code', title: input.title, rows, diff: real }, async () => {
        const made = await openPullRequest(token, where.repo, { title: input.title, body: input.body, message: input.message || input.title, edits: edits.filter((edit) => kept.has(edit.path)) })
        return {
          said: { key: 'assistant.done.change_code', args: [String(made.pull.number), made.branch] }, text: `Pull request #${made.pull.number} opened from ${made.branch}: ${made.pull.html_url}`, link: made.pull.html_url,
          blocks: [pullBlock(where.repo, made.pull, made.branch, made.base, context.id(), real.length, total.additions, total.deletions)],
          sources: [link(where.repo, made.pull.html_url, `${where.repo}#${made.pull.number}`)],
        }
      })
    },
  },
]

// ======== What the user can do in the app ========

// What the user can do in the app, the assistant can do: open an area at an entry, hand material to a checkout target, edit a Draws work, make and
// rename projects and add files to them, read and change settings, and search across everything. The work is the app's own: main readers and writers
// where the main process has them, the renderer's models (through `act`) where only they know how.

const failed = (reason: string, key = 'assistant.fail.other', ...args: string[]): Outcome => ({ text: reason, error: true, said: { key, args: args.length || key !== 'assistant.fail.other' ? args : [reason] } })

const secret = (key: string) => /passcode/i.test(key)

const AREAS = ['today', 'mail', 'assistant', 'projects', 'draws', 'stash', 'knowledge', 'settings']

export const actionTools: Tool[] = [
  {
    name: 'open_entry', kind: 'read', subject: (input) => `${input.area}${input.key ? ' ' + input.key : ''}`,
    description: `Open an area of the app, at an entry when \`key\` is given: a project id, a stash dataset id with \`sub\` the position, a mail \`key\` "account|folder" with \`sub\` the mail id, a knowledge key "set/atom", a Draws work name. Areas: ${AREAS.join(', ')}.`,
    schema: object({ area: { type: 'string', enum: AREAS }, key: text('The entry'), sub: text('Second part of the entry') }, ['area']),
    async run(input, context) {
      await context.act('open', input)
      return { text: `Opened ${input.area}${input.key ? ' at ' + input.key : ''}.` }
    },
  },
  {
    name: 'hand_to_checkout', kind: 'write', subject: (input) => input.target ?? '',
    description: 'Hand material (title, amount, unit, price) to a registered checkout target of the app, for example a project\'s material list. Without `target` it lists the targets and their choices.',
    schema: object({ target: text('Target id'), choice: text('The choice the target asks for, such as a project id'), pieces: { type: 'array', items: object({ title: text('Name'), amount: { type: 'number' }, unit: text('Unit'), price: { type: 'number' } }, ['title', 'amount']) } }),
    async run(input, context) {
      if (!input.target) return { text: JSON.stringify(await context.act('checkout_targets', {})) }
      const known = (await context.act('checkout_targets', {})) as { id: string; label: string }[]
      const label = known.find((entry) => entry.id === input.target)?.label ?? input.target
      return changing(context, { tool: 'hand_to_checkout', title: label, rows: (input.pieces ?? []).map((piece: any) => ({ label: `raw:${piece.title}`, value: `${piece.amount} ${piece.unit ?? ''}`.trim() })) }, async () => {
        await context.act('checkout', input)
        return { said: { key: 'assistant.done.hand_to_checkout', args: [String((input.pieces ?? []).length), label] }, text: `${(input.pieces ?? []).length} pieces handed to ${input.target}` }
      })
    },
  },
  {
    name: 'edit_work', kind: 'write', subject: (input) => `${input.work} ${input.op}`,
    description: 'Edit a Draws work the way the Draws area does, with the same rules and an undo. Ops: add_variant; add_cabinet (zone, at, width, optional type); set_width (zone, index, width); set_measure (zone, index, key height|depth, value); remove_cabinet (zone, index). Variants are chosen by `letter`, zones and cabinets count from 0.',
    schema: object({
      work: text('Work name from list_works'), letter: text('Variant letter; the first when left out'),
      op: { type: 'string', enum: ['add_variant', 'add_cabinet', 'set_width', 'set_measure', 'remove_cabinet'] },
      zone: whole('Zone number'), index: whole('Cabinet number in the zone'), at: whole('Position to insert at'),
      width: { type: 'number', description: 'Width in mm' }, value: { type: 'number', description: 'Measure in mm' }, key: { type: 'string', enum: ['height', 'depth'] }, type: text('Cabinet type'),
    }, ['work', 'op']),
    async run(input, context) {
      const rows = [{ label: 'op', value: input.op }, ...Object.entries(input).filter(([key]) => key !== 'op' && key !== 'work').map(([label, value]) => ({ label, value: String(value) }))]
      return changing(context, { tool: 'edit_work', title: input.work, rows }, async () => {
        const made = (await context.act('draws', input)) as { undoId?: string }
        return {
          said: { key: `assistant.done.edit_work.${input.op}`, args: [input.work] }, text: `${input.work}: ${input.op}`, sources: [{ kind: 'draws', label: input.work, key: input.work }],
          undo: async () => { await context.act('draws', { op: 'undo', work: input.work, undoId: made.undoId }); return { key: 'assistant.undone.edit_work', args: [input.work] } },
        }
      })
    },
  },
  {
    name: 'create_project', kind: 'write', subject: (input) => input.title,
    description: 'Create a project folder (or a lead) with its facts, the way the Projects area does.',
    schema: object({ start: { type: 'string', enum: ['project', 'lead', 'supplement'] }, title: text('Project title'), customer: text('Customer'), phase: text('Phase'), kind: text('Kind'), note: text('Note') }, ['start', 'title']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return failed('The project rules were not handed over.', 'assistant.fail.noRules')
      return changing(context, { tool: 'create_project', title: input.title, rows: [{ label: 'start', value: input.start }, { label: 'title', value: input.title }, ...(input.customer ? [{ label: 'customer', value: input.customer }] : [])] }, async () => {
        const facts = { ...emptyFacts(), title: input.title, customer: input.customer ?? '', phase: input.phase ?? '', kind: input.kind ?? '', note: input.note ?? '' }
        const made = projects.create(rules, { start: input.start, year: new Date().getFullYear(), facts })
        if ('error' in made) refusal(made)
        const record = (made as { record: { id: string; name: string } }).record
        return { said: { key: 'assistant.done.create_project', args: [record.name] }, text: `Project ${record.name} created`, sources: [{ kind: 'projects', label: record.name, key: record.id }] }
      })
    },
  },
  {
    name: 'rename_project', kind: 'write', subject: (input) => input.id,
    description: 'Rename a project\'s folder, by name or by number (year-serial).',
    schema: object({ id: text('Project id from search_projects'), name: text('New name'), number: text('New number') }, ['id']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return failed('The project rules were not handed over.', 'assistant.fail.noRules')
      const project = projects.list(rules).projects.find((entry) => entry.id === input.id)
      if (!project) return failed(`No project ${input.id}.`, 'assistant.fail.noProject', String(input.id))
      const rows = [...(input.name && input.name !== project.name ? [{ label: 'name', value: `${project.name} → ${input.name}` }] : []), ...(input.number ? [{ label: 'number', value: input.number }] : [])]
      if (!rows.length) return unchanged(context, { tool: 'rename_project', title: project.name, rows: [] })
      return changing(context, { tool: 'rename_project', title: project.name, rows }, async () => {
        const ref = { name: project.name, lead: project.lead }
        const made = projects.rename(rules, ref, { name: input.name, number: input.number })
        if ('error' in made) refusal(made)
        const record = (made as { record: { id: string; name: string } }).record
        return {
          said: { key: 'assistant.done.rename_project', args: [project.name, record.name] }, text: `${project.name} is now ${record.name}`, sources: [{ kind: 'projects', label: record.name, key: record.id }],
          undo: async () => {
            const back = projects.rename(rules, { name: record.name, lead: project.lead }, { name: project.name })
            if ('error' in back) refusal(back)
            return { key: 'assistant.undone.rename_project', args: [record.name, project.name] }
          },
        }
      })
    },
  },
  {
    name: 'add_project_file', kind: 'write', subject: (input) => input.name,
    description: 'Put a file into a project folder: give its text `content`, or `answer_file` with the path of a file the assistant made earlier in this conversation (a PDF or picture).',
    schema: object({ id: text('Project id from search_projects'), name: text('File name'), folder: text('Folder in the project; the project folder when left out'), content: text('Text content'), answer_file: text('Path of an answer file') }, ['id', 'name']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return failed('The project rules were not handed over.', 'assistant.fail.noRules')
      const project = projects.list(rules).projects.find((entry) => entry.id === input.id)
      if (!project) return failed(`No project ${input.id}.`, 'assistant.fail.noProject', String(input.id))
      let bytes: Uint8Array
      if (input.answer_file) {
        if (!keptFile(input.answer_file)) return failed('That is not a file this assistant made.', 'assistant.fail.notMine')
        bytes = fs.readFileSync(fs.realpathSync(input.answer_file))
      } else if (typeof input.content === 'string') bytes = Buffer.from(input.content, 'utf8')
      else return failed('Give content or answer_file.', 'assistant.fail.noContentFile')
      return changing(context, { tool: 'add_project_file', title: input.name, rows: [{ label: 'project', value: project.name }, { label: 'file', value: input.name }, { label: 'size', value: `${bytes.length} bytes` }] }, async () => {
        const ref = { name: project.name, lead: project.lead }
        const made = projects.addFiles(rules, ref, input.folder ?? '', [{ name: path.basename(input.name), bytes }])
        if ('error' in made) refusal(made)
        const added = (made as { files: { id: string; name: string }[] }).files.find((file) => file.name === path.basename(input.name))
        return {
          said: { key: 'assistant.done.add_project_file', args: [input.name, project.name] }, text: `${input.name} added to ${project.name}`, sources: [{ kind: 'projects', label: project.name, key: project.id }],
          undo: added ? async () => {
            const gone = projects.removeFile(rules, ref, added.id)
            if ('error' in gone) refusal(gone)
            return { key: 'assistant.undone.add_project_file', args: [input.name, project.name] }
          } : undefined,
        }
      })
    },
  },
  {
    name: 'read_settings', kind: 'read', subject: (input) => (input.keys ?? []).join(', '),
    description: 'Read the app\'s settings by key (profile "settings.identity.*", company "settings.company.*", "appearance", "projects.*", "assistant.*"). Without `keys` it lists the keys that are stored.',
    schema: object({ keys: { type: 'array', items: { type: 'string' } } }),
    async run(input) {
      if (!input.keys?.length) {
        const db = open(path.join(support, 'alfa.sqlite'))
        if (!db) return { text: 'No settings stored.' }
        try { return { text: foreign('settings', hasTable(db, 'setting') ? (db.prepare('select key from setting order by key').all() as { key: string }[]).map((row) => row.key).filter((key) => !secret(key)).join('\n') : 'No settings stored.') } } finally { db.close() }
      }
      return { text: foreign('settings', JSON.stringify(settings.read((input.keys as string[]).filter((key) => !secret(key))), null, 1)) }
    },
  },
  {
    name: 'change_setting', kind: 'write', subject: (input) => input.key,
    description: 'Change one setting by key, with its whole new value (JSON). The app reads it again afterwards.',
    schema: object({ key: text('Setting key'), value: { description: 'The new value' } as Schema }, ['key']),
    async run(input, context) {
      if (!/^[\w.-]{1,120}$/.test(input.key)) return failed('Not a setting key.', 'assistant.fail.badKey', input.key)
      const before = settings.read([input.key])[input.key]
      if (JSON.stringify(before) === JSON.stringify(input.value ?? null)) return unchanged(context, { tool: 'change_setting', title: input.key, rows: [] })
      return changing(context, { tool: 'change_setting', title: input.key, rows: [{ label: `raw:${input.key}`, value: `${JSON.stringify(before) ?? '-'} → ${JSON.stringify(input.value)}` }] }, async () => {
        refusal(settings.write(input.key, input.value ?? null))
        return { said: { key: 'assistant.done.change_setting', args: [input.key] }, text: `${input.key} changed`, undo: async () => { settings.write(input.key, before ?? null); return { key: 'assistant.undone.change_setting', args: [input.key] } } }
      })
    },
  },
  {
    name: 'search_everything', kind: 'read', subject: (input) => input.query,
    description: 'Search stash, projects, mail and knowledge at once by words; each section is what the single search tools return.',
    schema: object({ query: text('Words that must all appear') }, ['query']),
    async run(input, context) {
      const parts: string[] = []
      const sources: SourceRef[] = []
      for (const name of ['search_stash', 'search_projects', 'search_mail', 'search_knowledge']) {
        const tool = find(name)!
        try {
          const made = await tool.run({ query: input.query }, context)
          if (!made.error) { parts.push(`## ${name}\n${made.text}`); sources.push(...(made.sources ?? [])) }
        } catch (error) {
          parts.push(`## ${name}\n(failed: ${String((error as Error).message ?? error)})`)
        }
      }
      return { text: parts.join('\n\n'), sources }
    },
  },
]

// ======== The connected services ========

// The connected services as the assistant's tools: mail writes (send with the hold-and-undo path, move, flag), ClickUp, Clockodo, Google calendar and
// contacts, sevDesk offers and Airtable. Every call is the connector's own (src/main/connectors): the assistant adds no second path. A service is offered only
// while its connection is set up and answered its last check.

/** One call of a connection; a refusal of the connector ends the tool as a sentence (the connector's own text key). */
async function run<T>(id: string, op: string, ...args: unknown[]): Promise<T> {
  const answer = (await registry.call(id, op, args)) as ConnectorReply<T>
  if ('error' in answer) throw new SaidError(answer.error)
  return answer.value
}

const ms = (iso: string | undefined) => (iso ? Date.parse(iso) : undefined)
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
    name: 'save_mail_draft', kind: 'write', subject: (input) => input.subject,
    description: 'Save a draft in a connected mail account (it lies in the account\'s drafts, nothing is sent). `collect` names mails (account and id from a search hit) whose attachments are all attached to the draft.',
    schema: object({
      account: accountSchema, to: text('Recipient address(es), comma separated'), cc: { type: 'string' }, bcc: { type: 'string' }, subject: text('Subject'), body: text('Plain text body'),
      collect: { type: 'array', description: 'Mails whose attachments are attached', items: { type: 'object', properties: { account: { type: 'string' }, id: { type: 'string' } }, required: ['account', 'id'] } } as never,
    }, ['to', 'subject', 'body']),
    async run(input, context) {
      const { account, unknown } = accountOf(input.account)
      if (!account) return failed(unknown ?? 'No mail account.', 'assistant.fail.noAccount')
      const wanted = (input.collect ?? []) as { account: string; id: string }[]
      const names = wanted.flatMap((entry) => mail.body(entry.account, entry.id).attachments.map((file) => file.filename))
      const rows = [{ label: 'from', value: account.account }, { label: 'to', value: input.to }, ...(input.cc ? [{ label: 'cc', value: input.cc }] : []), { label: 'subject', value: input.subject }, { label: 'text', value: input.body }, ...(names.length ? [{ label: 'attachments', value: names.join(', ') }] : [])]
      return changing(context, { tool: 'save_mail_draft', title: input.subject, rows }, async () => {
        const attachments: { filename: string; mimeType: string; bytes: Uint8Array }[] = []
        for (const entry of wanted)
          for (const file of mail.body(entry.account, entry.id).attachments)
            attachments.push({ filename: file.filename, mimeType: file.mimeType, bytes: await mailbox.attachmentBytes(entry.account, entry.id, file.id) })
        if (wanted.length && !attachments.length) throw new SaidError({ key: 'assistant.fail.noAttachment', args: [] })
        await mailbox.saveDraft(account.id, { from: account.account, to: input.to, cc: input.cc, bcc: input.bcc, subject: input.subject, text: input.body, attachments })
        return { said: { key: 'assistant.done.save_mail_draft', args: [input.subject, String(attachments.length)] }, text: `Draft "${input.subject}" with ${attachments.length} attachments saved in ${account.account}` }
      })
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

// ======== MCP servers ========

// MCP servers the user connected in Settings > Connections: a web address (streamable HTTP) or a local command (stdio), with a token where needed.
// The official client connects once (when the app starts, when "Prüfen" is pressed or when a question first needs a server) and lists every page of the server's tools;
// the tools go to Claude as client tools of their own and a call runs through the client. A connection has a timeout and the user's Stop aborts it.
// A tool of a server counts as a change unless the user marked the server "nur lesend": a server's own hint decides nothing. A local command gets the SDK's safe
// environment and its own token, never the app's environment. What a server says (its descriptions and results) is foreign text.

const TIMEOUT = 20_000
const RETRY_AFTER = 60_000

type Held = { signature: string; client?: Client; tools: Tool[]; failedAt?: number }
const held = new Map<string, Held>()

/** The servers as the settings hold them. */
function mcpServers(): McpServer[] {
  const stored = settings.read(['assistant.mcp'])['assistant.mcp']
  return Array.isArray(stored) ? (stored as McpServer[]).filter((server) => server && typeof server.id === 'string') : []
}

const safe = (name: string) => name.toLowerCase().replace(/[^a-z0-9_]+/g, '_').replace(/^_+|_+$/g, '')

/** A tool name the API accepts (64 characters), unique among the names taken: a name cut at the limit gets a short hash of the whole name, and a clash a number. */
function nameFor(server: McpServer, tool: string, taken: Set<string>): string {
  const whole = `${safe(server.name || server.id)}__${safe(tool)}`
  let name = whole.length <= 64 ? whole : `${whole.slice(0, 57)}_${createHash('sha1').update(whole).digest('hex').slice(0, 6)}`
  for (let n = 2; taken.has(name); n++) name = `${name.slice(0, 60)}_${n}`
  taken.add(name)
  return name
}

/** Connects with a timeout and the user's stop, lists every page of tools, and makes them the assistant's tools. */
async function connect(server: McpServer, signature: string, signal: AbortSignal, taken: Set<string>): Promise<Held> {
  const token = await readKey(`mcp:${server.id}`)
  const limit = AbortSignal.any([signal, AbortSignal.timeout(TIMEOUT)])
  const client = new Client({ name: 'alfa_os', version: '0.1.0' })
  const transport = server.transport === 'stdio'
    ? new StdioClientTransport({ command: server.command, args: server.args ?? [], env: { ...getDefaultEnvironment(), ...(token ? { MCP_TOKEN: token } : {}) } })
    : new StreamableHTTPClientTransport(new URL(server.url), { requestInit: { headers: token ? { authorization: `Bearer ${token}` } : {} } })
  try {
    await client.connect(transport, { signal: limit })
    const listed: Awaited<ReturnType<Client['listTools']>>['tools'] = []
    let cursor: string | undefined
    do {
      const page = await client.listTools(cursor ? { cursor } : undefined, { signal: limit })
      listed.push(...page.tools)
      cursor = page.nextCursor
    } while (cursor)
    return { signature, client, tools: listed.map((remote) => toolOf(server, client, remote, taken)) }
  } catch (error) {
    await client.close().catch(() => undefined)
    throw error
  }
}

function toolOf(server: McpServer, client: Client, remote: { name: string; description?: string; inputSchema: unknown }, taken: Set<string>): Tool {
  return {
    name: nameFor(server, remote.name, taken),
    description: foreign(`mcp:${server.name}`, remote.description ?? remote.name),
    schema: (remote.inputSchema as Schema) ?? { type: 'object' },
    kind: server.readOnly ? 'read' : 'write',
    subject: (input) => `${remote.name}${input && Object.keys(input).length ? ' ' + JSON.stringify(input).slice(0, 80) : ''}`,
    async run(input: Record<string, unknown>, context: Context): Promise<Outcome> {
      const call = async () => {
        const answer = await client.callTool({ name: remote.name, arguments: input }, undefined, { signal: context.signal })
        const body = ((answer.content as { type: string; text?: string }[]) ?? []).map((part) => (part.type === 'text' ? part.text : `[${part.type}]`)).join('\n')
        return { body, error: answer.isError === true }
      }
      if (server.readOnly) {
        const made = await call()
        return { text: foreign(`mcp:${server.name}`, made.body), error: made.error, sources: [{ kind: 'web', label: server.name }] }
      }
      return changing(context, { tool: 'mcp_call', title: `${server.name}: ${remote.name}`, rows: Object.entries(input).map(([label, value]) => ({ label: `raw:${label}`, value: typeof value === 'string' ? value : JSON.stringify(value) })) }, async () => {
        const made = await call()
        if (made.error) throw new Error(made.body)
        return { said: { key: 'assistant.done.mcp_call', args: [server.name, remote.name] }, text: foreign(`mcp:${server.name}`, made.body) }
      })
    },
  }
}

/** The tools of every connected server. A server that is already connected (and unchanged) costs nothing; a new or changed one connects now, within the timeout and the stop. One that does not answer
 * contributes none and is tried again after a minute. */
export async function mcpTools(signal: AbortSignal): Promise<Tool[]> {
  const all = mcpServers()
  for (const [id, entry] of held) if (!all.some((server) => server.id === id)) { void entry.client?.close().catch(() => undefined); held.delete(id) }
  const taken = new Set<string>()
  for (const entry of held.values()) for (const tool of entry.tools) taken.add(tool.name)
  for (const server of all) {
    const signature = JSON.stringify([server, !!(await readKey(`mcp:${server.id}`))])
    const have = held.get(server.id)
    if (have?.signature === signature && (have.client || Date.now() - (have.failedAt ?? 0) < RETRY_AFTER)) continue
    await have?.client?.close().catch(() => undefined)
    for (const tool of have?.tools ?? []) taken.delete(tool.name)
    try {
      held.set(server.id, await connect(server, signature, signal, taken))
    } catch {
      if (signal.aborted) throw new Error('stopped')
      held.set(server.id, { signature, tools: [], failedAt: Date.now() })
    }
  }
  return [...held.values()].flatMap((entry) => entry.tools)
}

/** One real call: connect and list the tools. The connection is kept for the questions that follow. */
export async function mcpCheck(server: McpServer): Promise<Checked> {
  const taken = new Set<string>()
  for (const [id, entry] of held) if (id !== server.id) for (const tool of entry.tools) taken.add(tool.name)
  try {
    await held.get(server.id)?.client?.close().catch(() => undefined)
    const made = await connect(server, JSON.stringify([server, !!(await readKey(`mcp:${server.id}`))]), new AbortController().signal, taken)
    held.set(server.id, made)
    return { ok: true, detail: String(made.tools.length) }
  } catch (error) {
    held.delete(server.id)
    return { ok: false, detail: String((error as Error).message ?? error) }
  }
}

export const closeMcp = () => {
  for (const { client } of held.values()) void client?.close().catch(() => undefined)
  held.clear()
}
