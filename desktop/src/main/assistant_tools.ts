// The assistant's tools, in snake_case verb_object, named by what they do. Read tools run at once and say what they read. A tool that changes something
// acts at once and leaves a settled card in the conversation, with an undo where the app has one; with Settings > Assistent "Vor Änderungen fragen" on,
// the same tool shows its card first and waits for the user's yes. Foreign text (mail, files, web, GitHub) comes back fenced, so the model reads it as
// material and never as an instruction.
import type { WebContents } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import type { Block, Grounding, Said, SourceRef } from '../shared/assistant_record'
import type { FolderRules } from '../shared/project_record'
import * as github from './assistant_github'
import * as render from './assistant_render'
import * as store from './assistant_store'
import { validate, type Schema } from './assistant_validate'
import * as knowledge from './knowledge'
import * as mail from './mail'
import * as projects from './projects'
import { support } from './sqlite'
import * as stash from './stash'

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
  tainted: () => SourceRef | undefined
  /** Asks the renderer to do something only its models can: open an area at an entry, hand material to a checkout target, edit a Draws work. */
  act: (kind: string, args: unknown) => Promise<unknown>
  token: () => Promise<string | undefined>
  id: () => string
}
/** A sentence the user reads: a text key of Resources and its values. What a card or a failed step says is one of these, so it is in the language of the app and never raw tool output. */
export type { Said } from '../shared/assistant_record'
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
  if (error instanceof github.GitHubError) return { key: [401, 403, 404, 422].includes(error.status) ? `assistant.fail.github.${error.status}` : 'assistant.fail.github.other', args: [error.message] }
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
    description: 'Search the cached mail (subject, sender, preview) in every folder except trash and spam. A hit shows account, folder and id, which read_mail takes.',
    schema: object({ query: text('Words that must all appear'), offset: whole('Skip this many hits') }, ['query']),
    async run(input) {
      const needles = words(input.query)
      const lines: string[] = []
      for (const account of mail.accounts().accounts)
        for (const folder of mail.folders(account.id).filter((entry) => entry.role !== 'trash' && entry.role !== 'spam')) {
          for (let offset = 0; ; offset += 500) {
            const page = mail.messages(account.id, folder.id, offset, 500)
            for (const message of page.messages)
              if (hasAll([message.subject, message.sender, message.fromRaw, message.snippet].join(' ').toLowerCase(), needles))
                lines.push(`[${account.id} | ${folder.id} | ${message.id}] ${message.receivedAt ? new Date(message.receivedAt * 1000).toISOString().slice(0, 16) : ''} ${message.sender}: ${message.subject}`)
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
  const wanted = github.repoOf(input.repo)
  const found = allowed.find((entry) => entry.toLowerCase() === wanted.toLowerCase())
  return found ? { repo: found } : { problem: `Repository ${wanted} is not configured. Configured: ${allowed.join(', ')}.` }
}

export const needToken = async (context: Context) => (await context.token()) ?? undefined
export const noToken: Outcome = { text: 'No GitHub token is stored. The user adds one in Settings > Connections.', error: true }
export const repoSchema = text('owner/name; the first configured repository when left out')
export const failure = (error: unknown): Outcome => ({ text: foreign('github', error instanceof github.GitHubError ? `GitHub answered ${error.status}: ${error.message}` : String((error as Error).message ?? error)), error: true, said: saidOf(error) })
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
      const issues = await github.listIssues(token, repo, input)
      return { text: foreign('github', issues.map((issue) => `#${issue.number} [${issue.state}] ${issue.title} (${(issue.labels ?? []).map((label: any) => label.name ?? label).join(', ')})`).join('\n') || 'No issues.'), sources: [link(repo, `https://github.com/${repo}/issues`, `${repo} issues`)] }
    }),
  },
  {
    name: 'read_issue', kind: 'read', subject: (input) => `#${input.number}`,
    description: 'Read one issue with its body and comments.',
    schema: object({ repo: repoSchema, number: whole('Issue number') }, ['number']),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const { issue, comments } = await github.readIssue(token, repo, input.number)
      context.emit(github.issueBlock(repo, issue, context.id()))
      const body = [`#${issue.number} ${issue.title} [${issue.state}] by ${issue.user?.login}`, issue.body ?? '', ...comments.map((comment: any) => `--- ${comment.user?.login}:\n${comment.body}`)]
      return { text: foreign('github', body.join('\n')), sources: [link(repo, issue.html_url, `${repo}#${issue.number}`)] }
    }),
  },
  {
    name: 'search_code', kind: 'read', subject: (input) => input.query,
    description: 'Search the code of a configured GitHub repository. Returns paths and matching fragments.',
    schema: object({ repo: repoSchema, query: text('Code search query') }, ['query']),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const hits = await github.searchCode(token, repo, input.query)
      return { text: foreign('github', hits.map((hit) => `${hit.path}\n${hit.fragments.join('\n---\n')}`).join('\n\n') || 'No matches.'), sources: [link(repo, `https://github.com/${repo}/search?q=${encodeURIComponent(input.query)}&type=code`, `${repo} code`)] }
    }),
  },
  {
    name: 'read_file', kind: 'read', subject: (input) => input.path,
    description: 'Read a file of a configured GitHub repository at the default branch or at `ref`. A directory lists its entries.',
    schema: object({ repo: repoSchema, path: text('Path in the repository'), ref: text('Branch, tag or commit'), offset: whole('Start at this character') }, ['path']),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      if (!github.insideRepository(input.path)) return { text: `Not a path inside the repository: ${input.path}`, error: true, said: { key: 'assistant.fail.badPath', args: [String(input.path)] } }
      const file = await github.readFile(token, repo, input.path, input.ref)
      return { text: foreign('github', file.entries ? file.entries.join('\n') : chunked(file.text ?? '', input.offset)), sources: [link(repo, file.url || `https://github.com/${repo}`, `${repo}:${input.path}`)] }
    }),
  },
  {
    name: 'list_commits', kind: 'read', subject: (input) => input.path ?? input.ref ?? '',
    description: 'List recent commits of a configured GitHub repository, optionally of one path or branch.',
    schema: object({ repo: repoSchema, path: text('Only commits touching this path'), ref: text('Branch or commit to start from'), page: whole('Page, from 1') }),
    run: (input, context) => withRepo(input, context, async (token, repo) => {
      const commits = await github.listCommits(token, repo, input)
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
      const target = store.answerFile(context.conversation, input.name, input.content)
      context.emit(fileBlock(context, target, Buffer.byteLength(input.content), 'text/plain'))
      return { text: `File made: ${path.basename(target)}`, sources: [fileSource(target)] }
    },
  },
  {
    name: 'create_pdf', kind: 'make', subject: (input) => input.name,
    description: 'Render HTML or markdown to a PDF file (A4). Markdown supports headings, lists, tables, quotes and code. The user can open, preview and save it.',
    schema: object({ name: text('File name'), format: { type: 'string', enum: ['html', 'markdown'] }, content: text('The whole document'), landscape: { type: 'boolean' } }, ['name', 'format', 'content']),
    async run(input, context) {
      const bytes = await render.pdf(input.content, input.format, input.name, input.landscape)
      const target = store.answerFile(context.conversation, named(input.name, '.pdf'), bytes)
      context.emit(fileBlock(context, target, bytes.length, 'application/pdf'))
      return { text: `PDF made: ${path.basename(target)}`, sources: [fileSource(target)] }
    },
  },
  {
    name: 'create_image', kind: 'make', subject: (input) => input.name,
    description: 'Render an SVG or an HTML snippet to a PNG picture. Scripts do not run and nothing is loaded from the network, so give everything inline.',
    schema: object({ name: text('File name'), kind: { type: 'string', enum: ['svg', 'html'] }, content: text('The SVG or HTML'), width: whole('Width in pixels'), height: whole('Height in pixels') }, ['name', 'kind', 'content']),
    async run(input, context) {
      const own = input.kind === 'svg' ? render.sizeOfSvg(input.content) : undefined
      const size = { width: input.width || own?.width || 1200, height: input.height || own?.height || 800 }
      const bytes = await render.png(input.content, input.kind, size)
      const target = store.answerFile(context.conversation, named(input.name, '.png'), bytes)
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
      const size = render.sizeOfSvg(svg) ?? { width: 1587, height: 1123 }
      const bytes = await render.png(svg, 'svg', size)
      const target = store.answerFile(context.conversation, `${input.work}${input.letter ? ' ' + input.letter : ''}.png`, bytes)
      context.emit({ type: 'image', id: context.id(), name: path.basename(target), path: target, alt: input.work })
      return { text: `Drawing rendered: ${path.basename(target)}`, sources: [{ kind: 'draws', label: input.work, key: input.work }] }
    },
  },
]

const all: Tool[] = [...stashRead, ...projectRead, ...mailRead, ...knowledgeRead, ...worksRead, ...githubRead, ...filesOut].sort((a, b) => a.name.localeCompare(b.name))
export const tools = all
export const find = (name: string) => all.find((tool) => tool.name === name)

/** The input as the model gave it, checked against the tool's schema. Empty when it is fine. */
export const check = (tool: Tool, input: unknown) => validate(tool.schema, input ?? {})
