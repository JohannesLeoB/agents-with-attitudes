// The assistant's tools, in snake_case verb_object, named by what they do. Read tools run at once and say what they read. A tool that changes something
// acts at once and leaves a settled card in the conversation, with an undo where the app has one; with Settings > Assistent "Vor Änderungen fragen" on,
// the same tool shows its card first and waits for the user's yes. Foreign text (mail, files, web, GitHub) comes back fenced, so the model reads it as
// material and never as an instruction.
import { shell, type WebContents } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import type { Block, CardRow, Grounding, SourceRef } from '../shared/assistant_record'
import { counts, lineDiff } from '../shared/diff'
import type { FolderRules } from '../shared/project_record'
import * as github from './assistant_github'
import * as render from './assistant_render'
import * as store from './assistant_store'
import { validate, type Schema } from './assistant_validate'
import * as knowledge from './knowledge'
import * as mail from './mail'
import * as projects from './projects'
import { support } from './sqlite'
import { message } from './settings'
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
  undoWith: (card: string, undo: () => Promise<string>) => void
  /** Asks the renderer to do something only its models can: open an area at an entry, hand material to a checkout target, edit a Draws work. */
  act: (kind: string, args: unknown) => Promise<unknown>
  token: () => Promise<string | undefined>
  id: () => string
}
export type Outcome = { text: string; sources?: SourceRef[]; error?: boolean }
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
const object = (properties: Record<string, Schema>, required: string[] = []): Schema => ({ type: 'object', properties, required, additionalProperties: false })
const text = (description: string): Schema => ({ type: 'string', description })
const whole = (description: string): Schema => ({ type: 'integer', description, minimum: 0 })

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
const rulesOf = (context: Context) => context.grounding.rules as FolderRules | undefined

// ---------------------------------------------------------------------------------------------------------------------------------- app data

type Field = { id: string; name: string; role?: string }
type StashItem = { id: string; values: Record<string, string | number>; stock: { at: string; who: string; text: string; delta: number; after: number; reason: string }[] }
const roleField = (fields: Field[], role: string) => fields.find((field) => field.role === role)
const titleOf = (fields: Field[], item: StashItem) => String(item.values[(roleField(fields, 'title') ?? fields[0])?.id ?? ''] ?? item.id)
const stashSource = (dataset: string, item: StashItem, fields: Field[]): SourceRef => ({ kind: 'stash', label: titleOf(fields, item), key: dataset, sub: item.id })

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
const projectSource = (project: any): SourceRef => ({ kind: 'projects', label: project.name, key: project.id })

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
function repositoryOf(input: { repo?: string }, context: Context): { repo: string } | { problem: string } {
  const allowed = context.grounding.repositories
  if (!allowed.length) return { problem: 'No repository is configured in Settings.' }
  if (!input.repo) return { repo: allowed[0] }
  const wanted = github.repoOf(input.repo)
  const found = allowed.find((entry) => entry.toLowerCase() === wanted.toLowerCase())
  return found ? { repo: found } : { problem: `Repository ${wanted} is not configured. Configured: ${allowed.join(', ')}.` }
}

const needToken = async (context: Context) => (await context.token()) ?? undefined
const noToken: Outcome = { text: 'No GitHub token is stored. The user adds one in Settings > Connections.', error: true }
const repoSchema = text('owner/name; the first configured repository when left out')
const failure = (error: unknown): Outcome => ({ text: error instanceof github.GitHubError ? `GitHub answered ${error.status}: ${error.message}` : String((error as Error).message ?? error), error: true })
const link = (repo: string, url: string, label: string): SourceRef => ({ kind: 'github', label, url, key: repo })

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

// ---------------------------------------------------------------------------------------------------------------------------------- changes

const refused = (result: { error?: { key: string; args: string[] } }) => (result.error ? `${result.error.key} ${result.error.args.join(' ')}`.trim() : '')

/** Makes the change and leaves the card as its record. With "ask before changes" the card comes first and waits for the answer; `apply` runs only after a yes. */
export async function changing(context: Context, card: Omit<Extract<Block, { type: 'card' }>, 'type' | 'id' | 'state'>, apply: () => Promise<{ text: string; link?: string; blocks?: Block[]; sources?: SourceRef[]; undo?: () => Promise<string> }>): Promise<Outcome> {
  const shown: Extract<Block, { type: 'card' }> = { type: 'card', id: context.id(), state: 'pending', ...card }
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
    context.emit({ ...shown, state: 'confirmed', result: done.text, link: done.link, undo: !!done.undo })
    done.blocks?.forEach(context.emit)
    return { text: `Done: ${done.text}`, sources: done.sources }
  } catch (error) {
    const reason = String((error as Error).message ?? error)
    context.emit({ ...shown, state: 'failed', result: reason })
    return { text: `It failed: ${reason}`, error: true }
  }
}

const writes: Tool[] = [
  {
    name: 'change_stock', kind: 'write', subject: (input) => `${input.dataset} #${input.position}`,
    description: 'Change the quantity of one Stash entry. Give either the new count (`target`) or the difference (`delta`). It is booked in the stock history.',
    schema: object({ dataset: text('Dataset id'), position: whole('The number after # in a search hit'), target: { type: 'number', description: 'The new count' }, delta: { type: 'number', description: 'Add (positive) or take (negative)' }, reason: { type: 'string', enum: ['correction', 'project', 'purchase', 'loss', 'return'], description: 'Why' } }, ['dataset', 'position']),
    async run(input, context) {
      const { fields, items } = stash.items(input.dataset) as { fields: Field[]; items: StashItem[] }
      const item = items.find((entry) => entry.id === String(input.position))
      const quantity = roleField(fields, 'quantity')
      if (!item || !quantity) return { text: `No entry #${input.position} with a quantity in ${input.dataset}.`, error: true }
      const now = typeof item.values[quantity.id] === 'number' ? (item.values[quantity.id] as number) : 0
      const target = input.target ?? (input.delta !== undefined ? Math.round((now + input.delta) * 1e9) / 1e9 : undefined)
      if (target === undefined) return { text: 'Give either target or delta.', error: true }
      const rows: CardRow[] = [{ label: 'item', value: titleOf(fields, item) }, { label: 'quantity', value: `${now} -> ${target}` }, ...(input.reason ? [{ label: 'reason', value: input.reason }] : [])]
      return changing(context, { tool: 'change_stock', title: titleOf(fields, item), rows }, async () => {
        const answer = stash.setQuantity(input.dataset, Number(item.id), target, context.grounding.profile.name || 'alfa_os', '', input.reason ?? 'correction')
        if (answer.error) throw new Error(refused(answer))
        const who = context.grounding.profile.name || 'alfa_os'
        return {
          text: `${titleOf(fields, item)}: ${now} -> ${target}`, sources: [stashSource(input.dataset, item, fields)],
          undo: async () => {
            const back = stash.undoStock(input.dataset, Number(item.id), who, message('stash.history.undo'), message('stash.history.undoOf', '{1}'))
            if (back.error) throw new Error(refused(back))
            return `${titleOf(fields, item)}: ${target} -> ${now}`
          },
        }
      })
    },
  },
  {
    name: 'change_project', kind: 'write', subject: (input) => input.id,
    description: 'Change a project\'s facts: title, customer, phase, kind, note, favorite, archived, or values of its `fields`. Only what is given changes.',
    schema: object({ id: text('Project id from search_projects'), title: { type: 'string' }, customer: { type: 'string' }, phase: { type: 'string' }, kind: { type: 'string' }, note: { type: 'string' }, favorite: { type: 'boolean' }, archived: { type: 'boolean' }, fields: { type: 'object', description: 'Field id to new value' } }, ['id']),
    async run(input, context) {
      const rules = rulesOf(context)
      if (!rules) return { text: 'The project rules were not handed over.', error: true }
      const project = projects.list(rules).projects.find((entry) => entry.id === input.id)
      if (!project) return { text: `No project ${input.id}.`, error: true }
      const next = { ...project.facts, fields: { ...project.facts.fields } } as any
      const rows: CardRow[] = [{ label: 'project', value: project.name }]
      for (const key of ['title', 'customer', 'phase', 'kind', 'note', 'favorite', 'archived'] as const)
        if (input[key] !== undefined && input[key] !== (project.facts as any)[key]) {
          rows.push({ label: key, value: `${(project.facts as any)[key] || '-'} -> ${input[key]}` })
          next[key] = input[key]
        }
      for (const [name, value] of Object.entries((input.fields ?? {}) as Record<string, unknown>)) {
        rows.push({ label: name, value: `${project.facts.fields[name] ?? '-'} -> ${value}` })
        next.fields[name] = value
      }
      if (rows.length === 1) return { text: 'Nothing differs from what the project already says.', error: true }
      return changing(context, { tool: 'change_project', title: project.name, rows }, async () => {
        const answer = projects.write(rules, { name: project.name, lead: project.lead }, project.facts, next)
        if (answer.error) throw new Error(refused(answer))
        return { text: `${project.name} updated`, sources: [projectSource(project)] }
      })
    },
  },
  {
    name: 'draft_mail', kind: 'write', subject: (input) => input.subject,
    description: 'Write a mail draft. The assistant only composes: the draft opens in the user\'s mail program, which the user reads and sends. Nothing is sent from here.',
    schema: object({ to: text('Recipient address(es), comma separated'), cc: { type: 'string' }, subject: text('Subject'), body: text('Plain text body') }, ['to', 'subject', 'body']),
    async run(input, context) {
      const rows: CardRow[] = [{ label: 'to', value: input.to }, ...(input.cc ? [{ label: 'cc', value: input.cc }] : []), { label: 'subject', value: input.subject }, { label: 'text', value: input.body }]
      return changing(context, { tool: 'draft_mail', title: input.subject, rows }, async () => {
        const url = `mailto:${encodeURIComponent(input.to).replaceAll('%2C', ',')}?subject=${encodeURIComponent(input.subject)}&body=${encodeURIComponent(input.body)}${input.cc ? `&cc=${encodeURIComponent(input.cc)}` : ''}`
        await shell.openExternal(url)
        return { text: `Draft "${input.subject}" opened in the mail program` }
      })
    },
  },
  {
    name: 'create_issue', kind: 'write', subject: (input) => input.title,
    description: 'Create a new GitHub issue in a configured repository.',
    schema: object({ repo: repoSchema, title: text('Title'), body: text('Body in markdown'), labels: { type: 'array', items: { type: 'string' } } }, ['title', 'body']),
    async run(input, context) {
      const where = repositoryOf(input, context)
      if ('problem' in where) return { text: where.problem, error: true }
      const token = await needToken(context)
      if (!token) return noToken
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'title', value: input.title }, { label: 'text', value: input.body }, ...(input.labels?.length ? [{ label: 'labels', value: input.labels.join(', ') }] : [])]
      return changing(context, { tool: 'create_issue', title: input.title, rows }, async () => {
        const made = await github.createIssue(token, where.repo, { title: input.title, body: input.body, labels: input.labels })
        return { text: `Issue #${made.number} created: ${made.html_url}`, link: made.html_url, blocks: [github.issueBlock(where.repo, made, context.id())], sources: [link(where.repo, made.html_url, `${where.repo}#${made.number}`)] }
      })
    },
  },
  {
    name: 'create_issue_comment', kind: 'write', subject: (input) => `#${input.number}`,
    description: 'Post a comment on a GitHub issue or pull request of a configured repository.',
    schema: object({ repo: repoSchema, number: whole('Issue or pull request number'), body: text('Comment in markdown') }, ['number', 'body']),
    async run(input, context) {
      const where = repositoryOf(input, context)
      if ('problem' in where) return { text: where.problem, error: true }
      const token = await needToken(context)
      if (!token) return noToken
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'issue', value: `#${input.number}` }, { label: 'text', value: input.body }]
      return changing(context, { tool: 'create_issue_comment', title: `#${input.number}`, rows }, async () => {
        const made = await github.createComment(token, where.repo, input.number, input.body)
        return { text: `Comment posted: ${made.html_url}`, link: made.html_url, sources: [link(where.repo, made.html_url, `${where.repo}#${input.number}`)] }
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
      if ('problem' in where) return { text: where.problem, error: true }
      const token = await needToken(context)
      if (!token) return noToken
      const edits = input.files as github.Edit[]
      if (!edits.length) return { text: 'No files given.', error: true }
      for (const edit of edits) {
        if (edit.path.startsWith('/') || edit.path.split('/').some((part) => part === '..' || part === '.git') || edit.path.includes('\0')) return { text: `Not a path inside the repository: ${edit.path}`, error: true }
        if (!edit.delete && edit.content === undefined) return { text: `${edit.path}: give its whole content, or delete: true.`, error: true }
      }
      let diff
      try { diff = await github.diffOf(token, where.repo, edits) } catch (error) { return failure(error) }
      const total = diff.map((file) => counts(lineDiff(file.before, file.after))).reduce((sum, one) => ({ additions: sum.additions + one.additions, deletions: sum.deletions + one.deletions }), { additions: 0, deletions: 0 })
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'title', value: input.title }, { label: 'text', value: input.body }, { label: 'lines', value: `+${total.additions} -${total.deletions} in ${diff.length}` }]
      return changing(context, { tool: 'change_code', title: input.title, rows, diff }, async () => {
        const made = await github.openPullRequest(token, where.repo, { title: input.title, body: input.body, message: input.message || input.title, edits })
        return {
          text: `Pull request #${made.pull.number} opened from ${made.branch}: ${made.pull.html_url}`, link: made.pull.html_url,
          blocks: [github.pullBlock(where.repo, made.pull, made.branch, made.base, context.id(), diff.length, total.additions, total.deletions)],
          sources: [link(where.repo, made.pull.html_url, `${where.repo}#${made.pull.number}`)],
        }
      })
    },
  },
]

const all: Tool[] = [...stashRead, ...projectRead, ...mailRead, ...knowledgeRead, ...worksRead, ...githubRead, ...filesOut, ...writes].sort((a, b) => a.name.localeCompare(b.name))
export const tools = all
export const find = (name: string) => all.find((tool) => tool.name === name)

/** The tools as the API takes them, in a fixed order, with eager input streaming; the system prompt and these are the stable prefix that is cached. */
export const definitions = () => all.map((tool) => ({ name: tool.name, description: tool.description, input_schema: tool.schema as { type: 'object' }, eager_input_streaming: true }))

/** The input as the model gave it, checked against the tool's schema. Empty when it is fine. */
export const check = (tool: Tool, input: unknown) => validate(tool.schema, input ?? {})
