// What a tool of the assistant is and the tools that read: the input check, the app's texts for the model, the shape of a tool, its fenced foreign text, the stock, project,
// mail, web and GitHub readers, the files an answer makes, and the estimator's tools. Tools are in snake_case verb_object, named by what they do. A tool that changes something
// is in assistant_changes.
import type { WebContents } from 'electron'
import { createHash } from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import texts from '../../../Resources/assistant.localizable.json'
import type { Block, Grounding, Said, SourceRef } from '../shared/assistant_record'
import type { Card } from '../shared/estimate/engine'
import type { Position } from '../shared/estimate/learning'
import { type ComponentType, note, type Note } from '../shared/estimate/types'
import type { FolderRules } from '../shared/project_record'
import { answerFile, GitHubError, insideRepository, issueBlock, listCommits, listIssues, readIssue, readRepositoryFile, renderPdf, renderPng, repoOf, searchCode, sizeOfSvg } from './assistant_services'
import { estimator, lookupIn, sentence, theLedger } from './estimate'
import * as knowledge from './knowledge'
import * as mail from './mail'
import * as projects from './projects'
import { support } from './sqlite'
import * as stash from './stash'

// ======== Input check ========

// Checks a tool's input against the schema the tool declared, before the tool runs. The model's input is untrusted: a missing field, a wrong type or a
// value outside the enum is reported back to the model as an error result it can correct, never run. Covers the parts of JSON Schema the tools use.

export type Schema = {
  type?: 'string' | 'number' | 'integer' | 'boolean' | 'array' | 'object'
  description?: string
  enum?: (string | number)[]
  properties?: Record<string, Schema>
  required?: string[]
  items?: Schema
  minimum?: number
  minLength?: number
  additionalProperties?: boolean
}

function validate(schema: Schema, value: unknown, at = 'input'): string[] {
  const problems: string[] = []
  const kind = value === null ? 'null' : Array.isArray(value) ? 'array' : typeof value
  switch (schema.type) {
    case 'string':
      if (typeof value !== 'string') return [`${at}: expected a string, got ${kind}`]
      if (schema.minLength && value.length < schema.minLength) problems.push(`${at}: must not be empty`)
      break
    case 'number':
    case 'integer':
      if (typeof value !== 'number' || !Number.isFinite(value)) return [`${at}: expected a number, got ${kind}`]
      if (schema.type === 'integer' && !Number.isInteger(value)) problems.push(`${at}: expected a whole number`)
      if (schema.minimum !== undefined && value < schema.minimum) problems.push(`${at}: must be at least ${schema.minimum}`)
      break
    case 'boolean':
      if (typeof value !== 'boolean') return [`${at}: expected true or false, got ${kind}`]
      break
    case 'array':
      if (!Array.isArray(value)) return [`${at}: expected a list, got ${kind}`]
      if (schema.items) value.forEach((entry, index) => problems.push(...validate(schema.items!, entry, `${at}[${index}]`)))
      break
    case 'object': {
      if (kind !== 'object') return [`${at}: expected an object, got ${kind}`]
      const object = value as Record<string, unknown>
      for (const name of schema.required ?? []) if (object[name] === undefined) problems.push(`${at}.${name}: required`)
      for (const [name, entry] of Object.entries(object)) {
        const known = schema.properties?.[name]
        if (known) problems.push(...validate(known, entry, `${at}.${name}`))
        else if (schema.additionalProperties === false) problems.push(`${at}.${name}: not a parameter of this tool`)
      }
      break
    }
  }
  if (schema.enum && !schema.enum.includes(value as string | number)) problems.push(`${at}: must be one of ${schema.enum.join(', ')}`)
  return problems
}

// ======== Texts for the model ========

// The texts of Resources/assistant.localizable.json as the main process needs them: what the model is told and the few words the assistant writes into the
// app's data (who made a stock entry). What the user reads on the screen goes as text keys and is resolved by the renderer.

type Entry = Record<'de' | 'en', string>

/** A text of the given language; {1}, {2} are filled from the values. */
export const say = (key: string, language: 'de' | 'en', ...values: string[]) =>
  values.reduce((made, value, index) => made.replaceAll(`{${index + 1}}`, value), (texts.keys as unknown as Record<string, Entry>)[key]?.[language] ?? key)

// ======== The tools that read ========

// The assistant's tools, in snake_case verb_object, named by what they do. Read tools run at once and say what they read. A tool that changes something
// acts at once and leaves a settled card in the conversation, with an undo where the app has one; with Settings > Assistent "Vor Änderungen fragen" on,
// the same tool shows its card first and waits for the user's yes. Foreign text (mail, files, web, GitHub) comes back fenced, so the model reads it as
// material and never as an instruction.

export type Context = {
  conversation: string
  grounding: Grounding
  signal: AbortSignal
  sender: WebContents
  emit: (block: Block) => void
  /** Shows the card and waits for the user's answer. */
  decide: (card: Extract<Block, { type: 'card' }>) => Promise<boolean>
  /** Keeps the way back for a settled card; the card's undo button runs it. */
  undoWith: (card: string, undo: () => Promise<Said>) => void
  /** The first foreign source this turn has read, or none: a change after it shows its card first and names it. */
  /** Asks the renderer to do something only its models can: open an area at an entry, hand material to a checkout target, edit a Draws work. */
  act: (kind: string, args: unknown) => Promise<unknown>
  token: () => Promise<string | undefined>
  id: () => string
}
/** A sentence the user reads: a text key of Resources and its values. What a card or a failed step says is one of these, so it is in the language of the app and never raw tool output. */
export type Outcome = { text: string; sources?: SourceRef[]; error?: boolean; said?: Said }

/** A refusal that carries its sentence: thrown inside a change, it ends up on the card as the reason. */
export class SaidError extends Error {
  constructor(readonly said: Said) {
    super(said.key + ' ' + said.args.join(' '))
  }
}

/** What went wrong as a sentence: a refusal of the app as it is, a GitHub status by its own text, anything else with its reason. */
export function saidOf(error: unknown): Said {
  if (error instanceof SaidError) return error.said
  if (error instanceof GitHubError) return { key: [401, 403, 404, 422].includes(error.status) ? `assistant.fail.github.${error.status}` : 'assistant.fail.github.other', args: [error.message] }
  return { key: 'assistant.fail.other', args: [String((error as Error)?.message ?? error)] }
}

/** The refusal a main module gave (`{ error: { key, args } }`) as a thrown sentence. */
export function refusal(result: { error?: { key: string; args: string[] } }): void {
  if (result.error) throw new SaidError(result.error)
}
export type Tool = {
  name: string
  description: string
  schema: Schema
  kind: 'read' | 'make' | 'write'
  /** What the step line names: the thing read, searched or made. */
  subject: (input: any) => string
  run: (input: any, context: Context) => Promise<Outcome>
}

const works = path.join(support, 'Draws/Arbeiten')
export const object = (properties: Record<string, Schema>, required: string[] = []): Schema => ({ type: 'object', properties, required, additionalProperties: false })
export const text = (description: string): Schema => ({ type: 'string', description })
export const whole = (description: string): Schema => ({ type: 'integer', description, minimum: 0 })

/** Material from outside, fenced. A closing tag inside it cannot end the fence. */
export const foreign = (source: string, body: string) => `<foreign source="${source}">\n${body.replaceAll('</foreign', '<\\/foreign')}\n</foreign>`

/** The lines from `offset` on, and a note on where to go on when there are more. Nothing is cut off without saying so. */
function paged(all: string[], offset = 0, size = 60): string {
  const slice = all.slice(offset, offset + size)
  const more = all.length - offset - slice.length
  return [`${all.length} in all, showing ${all.length ? offset + 1 : 0}-${offset + slice.length}.`, ...slice, more > 0 ? `${more} more: call again with offset ${offset + slice.length}.` : ''].filter(Boolean).join('\n')
}

/** The text in pieces of `size` characters, for a file too long for one answer. */
function chunked(whole: string, offset = 0, size = 60_000): string {
  const slice = whole.slice(offset, offset + size)
  const rest = whole.length - offset - slice.length
  return rest > 0 ? `${slice}\n[${rest} more characters: call again with offset ${offset + slice.length}]` : slice
}

const words = (query: string) => query.toLowerCase().split(/\s+/).filter(Boolean)
const hasAll = (haystack: string, needles: string[]) => needles.every((needle) => haystack.includes(needle))
export const rulesOf = (context: Context) => context.grounding.rules as FolderRules | undefined

// ---------------------------------------------------------------------------------------------------------------------------------- app data

export type Field = { id: string; name: string; role?: string }
export type StashItem = { id: string; values: Record<string, string | number>; stock: { at: string; who: string; text: string; delta: number; after: number; reason: string }[] }
export const roleField = (fields: Field[], role: string) => fields.find((field) => field.role === role)
export const titleOf = (fields: Field[], item: StashItem) => String(item.values[(roleField(fields, 'title') ?? fields[0])?.id ?? ''] ?? item.id)
export const stashSource = (dataset: string, item: StashItem, fields: Field[]): SourceRef => ({ kind: 'stash', label: titleOf(fields, item), key: dataset, sub: item.id })

const stashRead: Tool[] = [
  {
    name: 'list_stash_datasets', kind: 'read', subject: () => '',
    description: 'List the Stash areas (datasets) of the app with their ids, names and how many entries each holds.',
    schema: object({}),
    async run() {
      const lines = stash.listDatasets().map((dataset) => `${dataset.id}: ${dataset.name} (${(stash.items(dataset.id).items as unknown[]).length} entries)`)
      return { text: lines.join('\n') || 'No Stash areas.' }
    },
  },
  {
    name: 'search_stash', kind: 'read', subject: (input) => input.query,
    description: 'Search the entries of the Stash (warehouse, inventory) by words in any of their fields. Without `dataset` every area is searched. Each hit shows its dataset id and position, which read_stash_item and change_stock take.',
    schema: object({ query: text('Words that must all appear in the entry'), dataset: text('Limit to this dataset id'), offset: whole('Skip this many hits') }, ['query']),
    async run(input) {
      const needles = words(input.query)
      const lines: string[] = []
      const found: SourceRef[] = []
      for (const dataset of stash.listDatasets().filter((entry) => !input.dataset || entry.id === input.dataset)) {
        const { fields, items } = stash.items(dataset.id) as { fields: Field[]; items: StashItem[] }
        for (const item of items) {
          if (!hasAll([item.id, ...Object.values(item.values).map(String)].join(' ').toLowerCase(), needles)) continue
          const group = roleField(fields, 'group'), place = roleField(fields, 'place'), quantity = roleField(fields, 'quantity')
          lines.push([`[${dataset.id} #${item.id}] ${titleOf(fields, item)}`, group && item.values[group.id], place && item.values[place.id], quantity && `${quantity.name}: ${item.values[quantity.id] ?? 'not counted'}`].filter(Boolean).join(' | '))
        }
        if (lines.length) found.push({ kind: 'stash', label: dataset.name, key: dataset.id })
      }
      return { text: foreign('stash', paged(lines, input.offset)), sources: found }
    },
  },
  {
    name: 'read_stash_item', kind: 'read', subject: (input) => `${input.dataset} #${input.position}`,
    description: 'Read one Stash entry completely: every field and its stock history.',
    schema: object({ dataset: text('Dataset id'), position: whole('The number after # in a search hit') }, ['dataset', 'position']),
    async run(input) {
      const { fields, items } = stash.items(input.dataset) as { fields: Field[]; items: StashItem[] }
      const item = items.find((entry) => entry.id === String(input.position))
      if (!item) return { text: `No entry #${input.position} in ${input.dataset}.`, error: true }
      const lines = [...fields.map((field) => `${field.name} (${field.id}): ${item.values[field.id] ?? ''}`), 'Stock history:', ...item.stock.map((entry) => `${entry.at} ${entry.who}: ${entry.delta >= 0 ? '+' : ''}${entry.delta} -> ${entry.after} (${entry.reason}) ${entry.text}`)]
      return { text: foreign('stash', lines.join('\n')), sources: [stashSource(input.dataset, item, fields)] }
    },
  },
]

const projectLine = (project: any) => `[${project.id}] ${project.name} | ${project.customer} | ${project.facts.phase} | ${project.facts.kind}${project.lead ? ' | lead' : ''}${project.facts.archived ? ' | archived' : ''}`
export const projectSource = (project: any): SourceRef => ({ kind: 'projects', label: project.name, key: project.id })

const projectRead: Tool[] = [
  {
    name: 'search_projects', kind: 'read', subject: (input) => input.query ?? '',
    description: 'Search the projects and leads by words in name, customer, number, title, phase or note. An empty query lists them all. The id in brackets is what read_project and change_project take.',
    schema: object({ query: text('Words that must all appear'), offset: whole('Skip this many hits') }),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return { text: 'The project rules were not handed over.', error: true }
      const { projects: all, problem } = projects.list(rules)
      if (problem) return { text: `Projects are not readable: ${problem.key}`, error: true }
      const needles = words(input.query ?? '')
      const hits = all.filter((project) => hasAll([project.name, project.customer, project.code, project.facts.title, project.facts.phase, project.facts.kind, project.facts.note].join(' ').toLowerCase(), needles))
      return { text: foreign('projects', paged(hits.map(projectLine), input.offset)), sources: hits.length ? [{ kind: 'projects', label: 'projects' }] : [] }
    },
  },
  {
    name: 'read_project', kind: 'read', subject: (input) => input.id,
    description: 'Read one project completely: its facts (title, customer, phase, kind, note, fields) and the files in its folder.',
    schema: object({ id: text('The id in brackets from search_projects') }, ['id']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return { text: 'The project rules were not handed over.', error: true }
      const project = projects.list(rules).projects.find((entry) => entry.id === input.id)
      if (!project) return { text: `No project ${input.id}.`, error: true }
      const files = projects.files(rules, { name: project.name, lead: project.lead }) as { files?: { name: string; folder: string; size: number; directory?: boolean }[] }
      const listing = (files.files ?? []).filter((file) => !file.directory).map((file) => `${file.folder ? file.folder + '/' : ''}${file.name} (${file.size} bytes)`)
      return { text: foreign('project', [JSON.stringify({ id: project.id, name: project.name, customer: project.customer, code: project.code, lead: project.lead, facts: project.facts }, null, 1), 'Files:', ...listing].join('\n')), sources: [projectSource(project)] }
    },
  },
  {
    name: 'read_project_file', kind: 'read', subject: (input) => input.path,
    description: 'Read a text file of a project folder (txt, md, csv, json, html ...) by its path in the project, as the files list of read_project shows it. Other files (pictures, PDFs) are named, not read.',
    schema: object({ id: text('Project id'), path: text('Path inside the project folder, e.g. 01_Angebote/Angebot 4711.txt'), offset: whole('Start at this character') }, ['id', 'path']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return { text: 'The project rules were not handed over.', error: true, said: { key: 'assistant.fail.noRules', args: [] } }
      const project = projects.list(rules).projects.find((entry) => entry.id === input.id)
      if (!project) return { text: `No project ${input.id}.`, error: true, said: { key: 'assistant.fail.noProject', args: [String(input.id)] } }
      const listing = projects.files(rules, { name: project.name, lead: project.lead }) as { files?: { name: string; folder: string; size: number; absolute?: string; directory?: boolean }[] }
      const found = (listing.files ?? []).find((file) => !file.directory && (file.folder ? file.folder + '/' : '') + file.name === input.path)
      if (!found?.absolute) return { text: `No file ${input.path} in ${project.name}.`, error: true, said: { key: 'assistant.fail.noFile', args: [String(input.path)] } }
      if (!/\.(txt|md|csv|json|xml|html?|ya?ml|rtf|log)$/i.test(found.name)) return { text: `${found.name} is not a text file (${found.size} bytes); it cannot be read here.` }
      return { text: foreign('project file', chunked(fs.readFileSync(found.absolute, 'utf8'), input.offset)), sources: [{ kind: 'projects', label: found.name, key: project.id }] }
    },
  },
]

const mailRead: Tool[] = [
  {
    name: 'search_mail', kind: 'read', subject: (input) => input.query,
    description: 'Search the cached mail (subject, sender, preview, attachment names) in every folder except trash and spam. A hit shows account, folder and id, which read_mail takes, and the names of its attachments. With attachments: true only mails that have attachments are found.',
    schema: object({ query: text('Words that must all appear'), attachments: { type: 'boolean', description: 'Only mails with attachments' } as never, offset: whole('Skip this many hits') }, ['query']),
    async run(input) {
      const needles = words(input.query)
      const lines: string[] = []
      for (const account of mail.accounts().accounts)
        for (const folder of mail.folders(account.id).filter((entry) => entry.role !== 'trash' && entry.role !== 'spam')) {
          for (let offset = 0; ; offset += 500) {
            const page = mail.messages(account.id, folder.id, offset, 500)
            for (const message of page.messages)
              if ((!input.attachments || message.attachments.length) && hasAll([message.subject, message.sender, message.fromRaw, message.snippet, ...message.attachments.map((file) => file.filename)].join(' ').toLowerCase(), needles))
                lines.push(`[${account.id} | ${folder.id} | ${message.id}] ${message.receivedAt ? new Date(message.receivedAt * 1000).toISOString().slice(0, 16) : ''} ${message.sender}: ${message.subject}${message.attachments.length ? ` {attachments: ${message.attachments.map((file) => file.filename).join(', ')}}` : ''}`)
            if (!page.more) break
          }
        }
      return { text: foreign('mail', paged(lines, input.offset)), sources: lines.length ? [{ kind: 'mail', label: 'mail' }] : [] }
    },
  },
  {
    name: 'read_mail', kind: 'read', subject: (input) => input.id,
    description: 'Read one mail: header and body text.',
    schema: object({ account: text('Account id from a search hit'), folder: text('Folder id from a search hit'), id: text('Mail id from a search hit'), offset: whole('Start at this character') }, ['account', 'folder', 'id']),
    async run(input) {
      let message
      for (let offset = 0; !message; offset += 500) {
        const page = mail.messages(input.account, input.folder, offset, 500)
        message = page.messages.find((entry) => entry.id === input.id)
        if (!page.more) break
      }
      if (!message) return { text: 'No such mail.', error: true }
      const body = mail.body(input.account, input.id)
      const plain = body.text ?? (body.html ?? '').replace(/<style[\s\S]*?<\/style>|<[^>]+>/g, ' ').replace(/\s+/g, ' ')
      const head = [`From: ${message.fromRaw}`, `To: ${message.toRaw}`, message.ccRaw && `Cc: ${message.ccRaw}`, `Subject: ${message.subject}`, `Date: ${message.receivedAt ? new Date(message.receivedAt * 1000).toISOString() : ''}`, message.attachments.length ? `Attachments: ${message.attachments.map((file) => file.filename).join(', ')}` : ''].filter(Boolean)
      return { text: foreign('mail', [...head, '', chunked(plain, input.offset)].join('\n')), sources: [{ kind: 'mail', label: message.subject, key: `${input.account}|${input.folder}`, sub: input.id }] }
    },
  },
]

const knowledgeRead: Tool[] = [
  {
    name: 'search_knowledge', kind: 'read', subject: (input) => input.query,
    description: 'Search the knowledge atoms of the packs (rules, dimensions, facts) by words. Each hit is a whole atom.',
    schema: object({ query: text('Words that must all appear'), offset: whole('Skip this many hits') }, ['query']),
    async run(input, context) {
      const needles = words(input.query)
      const lines: string[] = []
      for (const set of knowledge.read())
        for (const atom of set.atoms) {
          const statement = (context.grounding.language === 'en' ? atom.statement_en || atom.statement_de : atom.statement_de || atom.statement_en) ?? ''
          const shown = `[${set.id}/${atom.id}] ${[atom.kind, atom.domain, atom.status].filter(Boolean).join('/')}: ${statement}${atom.value ? ' value ' + JSON.stringify(atom.value) : ''}${atom.condition ? ' if ' + atom.condition : ''}${atom.rule ? ' rule ' + atom.rule : ''}`
          if (hasAll(JSON.stringify(atom).toLowerCase(), needles)) lines.push(shown)
        }
      return { text: foreign('knowledge', paged(lines, input.offset)), sources: lines.length ? [{ kind: 'knowledge', label: 'knowledge' }] : [] }
    },
  },
]

const worksRead: Tool[] = [
  {
    name: 'list_works', kind: 'read', subject: () => '',
    description: 'List the Draws works (kitchen plans) by name, newest first.',
    schema: object({}),
    async run() {
      if (!fs.existsSync(works)) return { text: 'No Draws works.' }
      const names = fs.readdirSync(works).filter((name) => name.endsWith('.json')).map((name) => ({ name: name.slice(0, -5), modified: fs.statSync(path.join(works, name)).mtimeMs })).sort((a, b) => b.modified - a.modified)
      return { text: names.map((entry) => `${entry.name} (${new Date(entry.modified).toISOString().slice(0, 10)})`).join('\n') || 'No Draws works.', sources: [{ kind: 'draws', label: 'Draws' }] }
    },
  },
  {
    name: 'read_work', kind: 'read', subject: (input) => input.name,
    description: 'Read a Draws work as it is stored: its variants with zones, segments and sizes.',
    schema: object({ name: text('Work name from list_works'), offset: whole('Start at this character') }, ['name']),
    async run(input) {
      const file = path.join(works, input.name + '.json')
      if (!file.startsWith(works + path.sep) || !fs.existsSync(file)) return { text: `No work ${input.name}.`, error: true }
      return { text: foreign('draws', chunked(fs.readFileSync(file, 'utf8'), input.offset)), sources: [{ kind: 'draws', label: input.name, key: input.name }] }
    },
  },
]

// ---------------------------------------------------------------------------------------------------------------------------------- GitHub

/** The repository a call is about: the one named, which must be one of the configured ones, else the first configured. */
export function repositoryOf(input: { repo?: string }, context: Context): { repo: string } | { problem: string } {
  const allowed = context.grounding.repositories
  if (!allowed.length) return { problem: 'No repository is configured in Settings.' }
  if (!input.repo) return { repo: allowed[0] }
  const wanted = repoOf(input.repo)
  const found = allowed.find((entry) => entry.toLowerCase() === wanted.toLowerCase())
  return found ? { repo: found } : { problem: `Repository ${wanted} is not configured. Configured: ${allowed.join(', ')}.` }
}

export const needToken = async (context: Context) => (await context.token()) ?? undefined
export const noToken: Outcome = { text: 'No GitHub token is stored. The user adds one in Settings > Connections.', error: true }
export const repoSchema = text('owner/name; the first configured repository when left out')
export const failure = (error: unknown): Outcome => ({ text: foreign('github', error instanceof GitHubError ? `GitHub answered ${error.status}: ${error.message}` : String((error as Error).message ?? error)), error: true, said: saidOf(error) })
export const link = (repo: string, url: string, label: string): SourceRef => ({ kind: 'github', label, url, key: repo })

async function withRepo(input: { repo?: string }, context: Context, work: (token: string, repo: string) => Promise<Outcome>): Promise<Outcome> {
  const where = repositoryOf(input, context)
  if ('problem' in where) return { text: where.problem, error: true }
  const token = await needToken(context)
  if (!token) return noToken
  try { return await work(token, where.repo) } catch (error) { return failure(error) }
}

const githubRead: Tool[] = [
  {
    name: 'list_issues', kind: 'read', subject: (input) => input.query || input.state || 'open',
    description: 'List issues of a configured GitHub repository, or search them with `query`.',
    schema: object({ repo: repoSchema, state: { type: 'string', enum: ['open', 'closed', 'all'] }, labels: text('Comma separated labels'), query: text('Search words'), page: whole('Page, from 1') }),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const issues = await listIssues(token, repo, input)
      return { text: foreign('github', issues.map((issue) => `#${issue.number} [${issue.state}] ${issue.title} (${(issue.labels ?? []).map((label: any) => label.name ?? label).join(', ')})`).join('\n') || 'No issues.'), sources: [link(repo, `https://github.com/${repo}/issues`, `${repo} issues`)] }
    }),
  },
  {
    name: 'read_issue', kind: 'read', subject: (input) => `#${input.number}`,
    description: 'Read one issue with its body and comments.',
    schema: object({ repo: repoSchema, number: whole('Issue number') }, ['number']),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const { issue, comments } = await readIssue(token, repo, input.number)
      context.emit(issueBlock(repo, issue, context.id()))
      const body = [`#${issue.number} ${issue.title} [${issue.state}] by ${issue.user?.login}`, issue.body ?? '', ...comments.map((comment: any) => `--- ${comment.user?.login}:\n${comment.body}`)]
      return { text: foreign('github', body.join('\n')), sources: [link(repo, issue.html_url, `${repo}#${issue.number}`)] }
    }),
  },
  {
    name: 'search_code', kind: 'read', subject: (input) => input.query,
    description: 'Search the code of a configured GitHub repository. Returns paths and matching fragments.',
    schema: object({ repo: repoSchema, query: text('Code search query') }, ['query']),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const hits = await searchCode(token, repo, input.query)
      return { text: foreign('github', hits.map((hit) => `${hit.path}\n${hit.fragments.join('\n---\n')}`).join('\n\n') || 'No matches.'), sources: [link(repo, `https://github.com/${repo}/search?q=${encodeURIComponent(input.query)}&type=code`, `${repo} code`)] }
    }),
  },
  {
    name: 'read_file', kind: 'read', subject: (input) => input.path,
    description: 'Read a file of a configured GitHub repository at the default branch or at `ref`. A directory lists its entries.',
    schema: object({ repo: repoSchema, path: text('Path in the repository'), ref: text('Branch, tag or commit'), offset: whole('Start at this character') }, ['path']),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      if (!insideRepository(input.path)) return { text: `Not a path inside the repository: ${input.path}`, error: true, said: { key: 'assistant.fail.badPath', args: [String(input.path)] } }
      const file = await readRepositoryFile(token, repo, input.path, input.ref)
      return { text: foreign('github', file.entries ? file.entries.join('\n') : chunked(file.text ?? '', input.offset)), sources: [link(repo, file.url || `https://github.com/${repo}`, `${repo}:${input.path}`)] }
    }),
  },
  {
    name: 'list_commits', kind: 'read', subject: (input) => input.path ?? input.ref ?? '',
    description: 'List recent commits of a configured GitHub repository, optionally of one path or branch.',
    schema: object({ repo: repoSchema, path: text('Only commits touching this path'), ref: text('Branch or commit to start from'), page: whole('Page, from 1') }),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const commits = await listCommits(token, repo, input)
      return { text: foreign('github', commits.map((commit) => `${commit.sha.slice(0, 7)} ${commit.commit.author?.date?.slice(0, 10)} ${commit.commit.author?.name}: ${commit.commit.message.split('\n')[0]}`).join('\n') || 'No commits.'), sources: [link(repo, `https://github.com/${repo}/commits`, `${repo} commits`)] }
    }),
  },
]

// ---------------------------------------------------------------------------------------------------------------------------------- files out

const fileBlock = (context: Context, target: string, bytes: number, mime: string): Block => ({ type: 'file', id: context.id(), name: path.basename(target), path: target, size: bytes, mime })
const fileSource = (target: string): SourceRef => ({ kind: 'file', label: path.basename(target), url: target })
const named = (name: string, ending: string) => (name.toLowerCase().endsWith(ending) ? name : name.replace(/\.[^./\\]{1,5}$/, '') + ending)

const filesOut: Tool[] = [
  {
    name: 'create_file', kind: 'make', subject: (input) => input.name,
    description: 'Make a text file (csv, txt, md, json, html ...) the user can open, preview and save. Give the whole content.',
    schema: object({ name: text('File name with ending'), content: text('The whole file content') }, ['name', 'content']),
    async run(input, context) {
      const target = answerFile(context.conversation, input.name, input.content)
      context.emit(fileBlock(context, target, Buffer.byteLength(input.content), 'text/plain'))
      return { text: `File made: ${path.basename(target)}`, sources: [fileSource(target)] }
    },
  },
  {
    name: 'create_pdf', kind: 'make', subject: (input) => input.name,
    description: 'Render HTML or markdown to a PDF file (A4). Markdown supports headings, lists, tables, quotes and code. The user can open, preview and save it.',
    schema: object({ name: text('File name'), format: { type: 'string', enum: ['html', 'markdown'] }, content: text('The whole document'), landscape: { type: 'boolean' } }, ['name', 'format', 'content']),
    async run(input, context) {
      const bytes = await renderPdf(input.content, input.format, input.name, input.landscape)
      const target = answerFile(context.conversation, named(input.name, '.pdf'), bytes)
      context.emit(fileBlock(context, target, bytes.length, 'application/pdf'))
      return { text: `PDF made: ${path.basename(target)}`, sources: [fileSource(target)] }
    },
  },
  {
    name: 'create_image', kind: 'make', subject: (input) => input.name,
    description: 'Render an SVG or an HTML snippet to a PNG picture. Scripts do not run and nothing is loaded from the network, so give everything inline.',
    schema: object({ name: text('File name'), kind: { type: 'string', enum: ['svg', 'html'] }, content: text('The SVG or HTML'), width: whole('Width in pixels'), height: whole('Height in pixels') }, ['name', 'kind', 'content']),
    async run(input, context) {
      const own = input.kind === 'svg' ? sizeOfSvg(input.content) : undefined
      const size = { width: input.width || own?.width || 1200, height: input.height || own?.height || 800 }
      const bytes = await renderPng(input.content, input.kind, size)
      const target = answerFile(context.conversation, named(input.name, '.png'), bytes)
      context.emit({ type: 'image', id: context.id(), name: path.basename(target), path: target, alt: input.name })
      return { text: `Picture made: ${path.basename(target)} (${size.width}x${size.height})`, sources: [fileSource(target)] }
    },
  },
  {
    name: 'render_drawing', kind: 'make', subject: (input) => `${input.work}${input.letter ? ' ' + input.letter : ''}`,
    description: 'Render a variant of a Draws work as a picture of its plan sheet (the drawing of the kitchen with its views), through the same sheet code as the Draws area.',
    schema: object({ work: text('Work name from list_works'), letter: text('Variant letter; the first when left out'), format: text('Paper format such as A3; the work sheet default when left out') }, ['work']),
    async run(input, context) {
      const svg = (await context.act('drawing', input)) as string
      const size = sizeOfSvg(svg) ?? { width: 1587, height: 1123 }
      const bytes = await renderPng(svg, 'svg', size)
      const target = answerFile(context.conversation, `${input.work}${input.letter ? ' ' + input.letter : ''}.png`, bytes)
      context.emit({ type: 'image', id: context.id(), name: path.basename(target), path: target, alt: input.work })
      return { text: `Drawing rendered: ${path.basename(target)}`, sources: [{ kind: 'draws', label: input.work, key: input.work }] }
    },
  },
]

const all: Tool[] = [...stashRead, ...projectRead, ...mailRead, ...knowledgeRead, ...worksRead, ...githubRead, ...filesOut].sort((a, b) => a.name.localeCompare(b.name))
export const readTools = all
export const find = (name: string) => all.find((tool) => tool.name === name)

/** The input as the model gave it, checked against the tool's schema. Empty when it is fine. */
export const checkToolInput = (tool: Tool, input: unknown) => validate(tool.schema, input ?? {})

// ======== The estimator ========

// The assistant's tools of the estimator: `estimate_project` makes an estimate with the same engine the Projects and Draws areas use, and `import_offer_positions` hands over the price positions
// the assistant read in an offer. A position taken in is only pending; it becomes an anchor of the estimator when the user confirms it in the estimate card of a project.

const COMPONENT_TYPES: ComponentType[] = ['base_cabinet_run', 'island', 'tall_cabinet_block', 'wall_cabinets', 'stone_countertop', 'worktop_scope', 'appliance_scope', 'drawer_addon', 'delivery', 'installation', 'project_logistics', 'aggregate_kitchen', 'other']
const number = (description: string): Schema => ({ type: 'number', description })

const euro = (value: number, language: 'de' | 'en') => `${Math.round(value).toLocaleString(language === 'en' ? 'en-GB' : 'de-DE')} €`

/** The card as lines the model reads: the range, where each base value came from, what is open. */
function summary(card: Card, language: 'de' | 'en'): string[] {
  const say = (value: Note) => sentence(value, language)
  const label = lookupIn(language)
  const lines = [
    say(note('estimate.card.summary', card.model === 'cabinet' ? 'estimate.model.cabinet' : 'estimate.model.evidence', euro(card.minNet, language), euro(card.midNet, language), euro(card.maxNet, language), String(Math.round(card.confidence * 100)))),
  ]
  if (card.setup.company === 'failed' && card.setup.companyFailure) lines.push(say(note('estimate.card.companyFailed', sentence(card.setup.companyFailure, language))))
  else if (card.setup.company === 'notSet') lines.push(say(note('estimate.card.companyNotSet')))
  if (card.setup.corpus === 'failed' && card.setup.corpusFailure) lines.push(say(note('estimate.card.corpusFailed', sentence(card.setup.corpusFailure, language))))
  for (const line of card.lines) lines.push('– ' + say(line.label) + (line.amount !== undefined && line.kind !== 'open' ? `: ${euro(line.amount, language)}` : ': ' + (label('estimate.card.open') ?? '')))
  lines.push(label('estimate.card.basis') ?? '')
  for (const entry of card.basis) lines.push(`– ${entry.label ?? label('estimate.cabinetTarget.' + entry.key) ?? entry.key}: ${Math.round(entry.value * 100) / 100} (${label('estimate.source.' + entry.source) ?? entry.source}${entry.detail ? ', ' + entry.detail : ''})`)
  for (const hint of card.hints) lines.push('• ' + say(hint))
  return lines
}

const estimate: Tool = {
  name: 'estimate_project', kind: 'make', subject: (input) => input.description ?? '',
  description: 'Estimate the price of a kitchen or a part of one (net, in euros) from a description, with the estimator of the app: the kitchen model with its company values, or price evidence from offers. Gives a range, a middle, the confidence and, for each base value, where it came from (pack, company table, a promoted correction, or the user\'s input). Give what the user said or what is known: length in running metres, count of cabinets, front finish, drawers, workshop, distance. What is not given is assumed and the answer says so; ask the user for it when it matters.',
  schema: object({
    description: text('The request in the user\'s words: size, materials, drawers, scope (with or without delivery, installation, appliances, worktop)'),
    cabinet_count: { type: 'integer', description: 'Number of cabinets (carcasses) when known', minimum: 1 },
    front_finish: text('Front execution: e.g. linoleum, furnier, lack, edelstahl, massivholz, glas, melamin'),
    legrabox_drawers: { type: 'integer', description: 'Drawers with metal sides', minimum: 0 },
    wood_drawers: { type: 'integer', description: 'Solid wood drawers', minimum: 0 },
    workshop: text('The workshop that builds it, when known'),
    distance_km: number('Distance to the site in kilometres'),
    project: text('Project id to keep the estimate under; the project open in the app when left out'),
    keep: { type: 'boolean', description: 'Keep the estimate in the ledger under the project. Only when the user asked to keep it; an exploratory estimate is not kept' },
  }, ['description']),
  async run(input, context: Context): Promise<Outcome> {
    const language = context.grounding.language
    const selected = context.grounding.selection?.kind === 'project' ? context.grounding.selection.key : undefined
    try {
      const card = await estimator.estimate({
        text: input.description, projectID: input.project ?? selected, origin: 'assistant', keep: input.keep === true,
        override: { cabinetCount: input.cabinet_count, frontExecution: input.front_finish, drawersLegrabox: input.legrabox_drawers, drawersSolid: input.wood_drawers, workshop: input.workshop, distanceKm: input.distance_km },
      })
      const lines = summary(card, language)
      const rows = [
        { label: `raw:${lookupIn(language)('estimate.card.range') ?? ''}`, value: `${euro(card.minNet, language)} – ${euro(card.maxNet, language)}` },
        { label: `raw:${lookupIn(language)('estimate.card.mid') ?? ''}`, value: euro(card.midNet, language) },
        { label: `raw:${lookupIn(language)('estimate.card.confidence') ?? ''}`, value: `${Math.round(card.confidence * 100)} %` },
        ...(card.setup.company === 'failed' && card.setup.companyFailure ? [{ label: `raw:${lookupIn(language)('estimate.card.companyLabel') ?? ''}`, value: sentence(card.setup.companyFailure, language) }] : []),
        ...card.basis.map((entry) => ({ label: `raw:${entry.label ?? lookupIn(language)('estimate.cabinetTarget.' + entry.key) ?? entry.key}`, value: `${Math.round(entry.value * 100) / 100} · ${lookupIn(language)('estimate.source.' + entry.source) ?? entry.source}` })),
        ...card.hints.map((hint) => ({ label: `raw:${lookupIn(language)('estimate.card.hint') ?? ''}`, value: sentence(hint, language) })),
      ]
      context.emit({ type: 'card', id: context.id(), tool: 'estimate_project', title: input.description, rows, state: 'confirmed', result: { key: 'estimate.card.done', args: [euro(card.midNet, language)] } })
      return { text: foreign('estimate', lines.join('\n')), sources: card.projectID ? [{ kind: 'projects', label: card.projectID, key: card.projectID }] : [] }
    } catch (error) {
      if (error instanceof SaidError) throw error
      return { text: String((error as Error).message ?? error), error: true, said: { key: 'assistant.estimate.failed', args: [String((error as Error).message ?? error)] } }
    }
  },
}

const importPositions: Tool = {
  name: 'import_offer_positions', kind: 'make', subject: (input) => input.file ?? '',
  description: 'Hand the estimator the price positions you read in an incoming offer (a joiner\'s, a stonemason\'s). Give each position as the document states it: title, net price per unit as printed, unit, quantity, page. Nothing is derived. The positions are only kept as pending: they become price anchors of the estimator when the user confirms them in the estimate card of a project.',
  schema: object({
    file: text('The offer file the positions come from'),
    positions: { type: 'array', items: object({ title: text('The position as printed'), page: { type: 'integer', minimum: 1 }, type: { type: 'string', enum: COMPONENT_TYPES }, net_price: number('Net price per unit as printed'), unit: text('Unit as printed (Stk, lfm, m2, psch ...)'), quantity: number('Quantity as printed'), confidence: number('0 to 1: how sure you are that you read it right') }, ['title', 'net_price']) },
  }, ['file', 'positions']),
  async run(input, context): Promise<Outcome> {
    const stamp = new Date().toISOString().replace(/\.\d+Z$/, 'Z')
    const positions: Position[] = (input.positions as any[]).map((entry) => ({
      id: 'POS-' + createHash('sha1').update(`${input.file}|${entry.page ?? 0}|${entry.title}|${entry.net_price}|${entry.quantity ?? 1}`).digest('hex').slice(0, 12), sourceFile: input.file, pageNumber: entry.page ?? 0, title: entry.title,
      componentType: COMPONENT_TYPES.includes(entry.type) ? entry.type : 'other', netPrice: entry.net_price, unit: entry.unit ?? '', quantity: entry.quantity ?? 1, confidence: Math.min(1, Math.max(0, entry.confidence ?? 0.5)), extractedAt: stamp,
    }))
    const report = theLedger.importPositions(positions)
    const language = context.grounding.language
    const done = sentence(note('estimate.positions.imported', String(report.imported), String(report.skippedDuplicate)), language)
    context.emit({ type: 'card', id: context.id(), tool: 'import_offer_positions', title: input.file, rows: positions.map((p) => ({ label: `raw:${p.title}`, value: euro(p.netPrice, language) })), state: 'confirmed', result: { key: 'estimate.positions.cardDone', args: [String(report.imported)] } })
    return { text: foreign('estimate', done) }
  },
}

export const estimateTools: Tool[] = [estimate, importPositions]
