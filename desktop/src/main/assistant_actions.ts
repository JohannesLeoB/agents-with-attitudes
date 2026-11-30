// What the user can do in the app, the assistant can do: open an area at an entry, hand material to a checkout target, edit a Draws work, make and
// rename projects and add files to them, read and change settings, and search across everything. The work is the app's own: main readers and writers
// where the main process has them, the renderer's models (through `act`) where only they know how.
import fs from 'node:fs'
import path from 'node:path'
import type { SourceRef } from '../shared/assistant_record'
import { emptyFacts } from '../shared/project_facts'
import * as store from './assistant_store'
import { changing, unchanged } from './assistant_changes'
import { find, foreign, object, refusal, rulesOf, text, whole, type Outcome, type Tool } from './assistant_tools'
import type { Schema } from './assistant_validate'
import * as projects from './projects'
import * as settings from './settings'
import { hasTable, open, support } from './sqlite'

const failed = (reason: string, key = 'assistant.fail.other', ...args: string[]): Outcome => ({ text: reason, error: true, said: { key, args: args.length ? args : [reason] } })

/** Settings the assistant neither writes nor reads: the keys that hold MCP server commands, the repositories it may work in, its own ask switch, the lock and the passcode are changed in Settings by the user. */
const guarded = (key: string) => /passcode/i.test(key) || /^settings\.lock/.test(key) || /^assistant\.(mcp|ask|repositories)/.test(key)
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
        if (!store.kept(input.answer_file)) return failed('That is not a file this assistant made.', 'assistant.fail.notMine')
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
      if (guarded(input.key)) return failed(`${input.key} is changed in Settings by the user, not by the assistant.`, 'assistant.fail.keyGuarded', input.key)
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
