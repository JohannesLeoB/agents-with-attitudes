// The tools that change something in the app or in GitHub. Each acts at once and leaves a card as its record; with Settings > Assistent "Vor Änderungen
// fragen" on, the card comes first and waits for the yes. A change that changes nothing is no change: its card says so and nothing is written.
// What a card says (its sentence, the reason of a failure) is a text key of Resources; what the model is told stays plain English.
import { shell } from 'electron'
import type { Block, CardRow, Said, SourceRef } from '../shared/assistant_record'
import { counts, lineDiff } from '../shared/diff'
import * as github from './assistant_github'
import { say } from './assistant_say'
import {
  type Context, failure, link, needToken, noToken, object, type Outcome, projectSource, refusal, repoSchema, repositoryOf, roleField, rulesOf, SaidError, saidOf, stashSource, text, titleOf,
  type Tool, whole, type Field, type StashItem,
} from './assistant_tools'
import * as projects from './projects'
import { message } from './settings'
import * as stash from './stash'

type Card = Extract<Block, { type: 'card' }>
type Applied = { said: Said; text: string; link?: string; blocks?: Block[]; sources?: SourceRef[]; undo?: () => Promise<Said> }

/** Makes the change and leaves the card as its record. `apply` runs at once when the change follows only the user's own words; it waits for the yes when the settings ask first, and always when
 * the turn has read foreign content (a mail, a web page, an issue, a tool's answer): what is written there must not be able to make the assistant act. The card names that source. */
export async function changing(context: Context, card: Omit<Card, 'type' | 'id' | 'state'>, apply: () => Promise<Applied>): Promise<Outcome> {
  const from = context.tainted()
  const shown: Card = { type: 'card', id: context.id(), state: 'pending', ...(from ? { from } : {}), ...card }
  if (context.grounding.ask || from) {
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
        const made = await github.createIssue(token, where.repo, { title: input.title, body: input.body, labels: input.labels })
        return { said: { key: 'assistant.done.create_issue', args: [String(made.number)] }, text: `Issue #${made.number} created: ${made.html_url}`, link: made.html_url, blocks: [github.issueBlock(where.repo, made, context.id())], sources: [link(where.repo, made.html_url, `${where.repo}#${made.number}`)] }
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
        const made = await github.createComment(token, where.repo, input.number, input.body)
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
      const edits = input.files as github.Edit[]
      if (!edits.length) return bad('No files given.', 'assistant.fail.noFiles')
      for (const edit of edits) {
        if (!github.insideRepository(edit.path)) return bad(`Not a path inside the repository: ${edit.path}`, 'assistant.fail.badPath', edit.path)
        // Workflows run with the repository's secrets before anyone reviews them: they are changed by hand.
        if (/^\.github(\/|$)/i.test(edit.path)) return bad(`${edit.path} is under .github: workflows run with the repository's secrets before review, so the user changes them by hand.`, 'assistant.fail.githubDir', edit.path)
        if (!edit.delete && edit.content === undefined) return bad(`${edit.path}: give its whole content, or delete: true.`, 'assistant.fail.noContent', edit.path)
      }
      let diff
      try { diff = await github.diffOf(token, where.repo, edits) } catch (error) { return failure(error) }
      // Files whose new content is what is already there change nothing.
      const real = diff.filter((file) => file.before !== file.after)
      if (!real.length) return unchanged(context, { tool: 'change_code', title: input.title, rows: [{ label: 'repository', value: where.repo }] })
      const total = real.map((file) => counts(lineDiff(file.before, file.after))).reduce((sum, one) => ({ additions: sum.additions + one.additions, deletions: sum.deletions + one.deletions }), { additions: 0, deletions: 0 })
      const rows: CardRow[] = [{ label: 'repository', value: where.repo }, { label: 'title', value: input.title }, { label: 'text', value: input.body }, { label: 'lines', value: `+${total.additions} −${total.deletions} · ${real.length}` }]
      const kept = new Set(real.map((file) => file.path))
      return changing(context, { tool: 'change_code', title: input.title, rows, diff: real }, async () => {
        const made = await github.openPullRequest(token, where.repo, { title: input.title, body: input.body, message: input.message || input.title, edits: edits.filter((edit) => kept.has(edit.path)) })
        return {
          said: { key: 'assistant.done.change_code', args: [String(made.pull.number), made.branch] }, text: `Pull request #${made.pull.number} opened from ${made.branch}: ${made.pull.html_url}`, link: made.pull.html_url,
          blocks: [github.pullBlock(where.repo, made.pull, made.branch, made.base, context.id(), real.length, total.additions, total.deletions)],
          sources: [link(where.repo, made.pull.html_url, `${where.repo}#${made.pull.number}`)],
        }
      })
    },
  },
]

export { SaidError }
