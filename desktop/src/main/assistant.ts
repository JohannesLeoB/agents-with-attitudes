// The assistant: the Claude client and the conversation loop of the main process. Every request streams; thinking is adaptive and summarized; client
// tools stream their input eagerly and are validated before they run; tools and system are the cached prefix; refusal, max_tokens and pause_turn are
// handled by name; errors are the SDK's typed ones. The loop has no cap of its own: it ends when the model ends or the user stops it.
// The assistant is four files: this loop (with the stand-in client for checks), assistant_tools (what a tool is, the tools that read, the estimator's),
// assistant_changes (the tools that change something: the app's own, the connected services, MCP servers) and assistant_services (what it keeps and what it reaches out to).
import Anthropic, { toFile } from '@anthropic-ai/sdk'
import { app, type WebContents } from 'electron'
import { randomUUID } from 'node:crypto'
import fs from 'node:fs'
import { type AssistantEvent, type Block, type Checked, type Conversation, fold, type Grounding, type KeyKind, type McpServer, type ModelEntry, type NoticeKind, type Said, type Send, type SourceRef, takeSuggestions, type Turn, type TurnStatus } from '../shared/assistant_record'
import { actionTools, closeMcp, connectorTools, mcpCheck, mcpTools, writes } from './assistant_changes'
import { attachedFile, attachFile, changeConversation, createConversation, getConversation, githubCall, keyState, listConversations, listIssues, readKey, releaseConversation, removeConversation, setKey, type Stored, viewConversation, writeConversation } from './assistant_services'
import { checkToolInput, type Context, estimateTools, foreign, type Outcome, readTools, SaidError, saidOf, say } from './assistant_tools'
import * as lock from './lock'
import * as stash from './stash'

// ======== The loop ========

const DEFAULT_MODEL = 'claude-opus-5-5'
// A test-only override: a packaged app ignores it, and nothing in the app's texts or settings mentions it.
const stubFile = app.isPackaged ? undefined : process.env.ALFA_ASSISTANT_STUB

// ---------------------------------------------------------------------------------------------------------------------------------- the client

type Client = Anthropic | ReturnType<typeof stubClient>
let stub: ReturnType<typeof stubClient> | undefined

async function clientFor(): Promise<Client | undefined> {
  if (stubFile) return (stub ??= stubClient(stubFile))
  const key = await readKey('claude')
  return key ? new Anthropic({ apiKey: key }) : undefined
}

async function githubToken() {
  return stubFile ? (stub ??= stubClient(stubFile)).githubToken : readKey('github')
}

let modelList: { models: ModelEntry[]; error?: { kind: NoticeKind; text: string } } | undefined

/** The models the server lists. Kept after the first answer: a question does not ask again; Settings asks fresh (`fresh`), and a new key forgets the list. */
export async function models(fresh = false): Promise<{ models: ModelEntry[]; error?: { kind: NoticeKind; text: string } }> {
  if (modelList && !fresh && !modelList.error) return modelList
  const client = await clientFor()
  if (!client) return { models: [], error: { kind: 'no_key', text: '' } }
  try {
    const found: ModelEntry[] = []
    const page = (await client.models.list({ limit: 1000 } as never)) as { data: any[] }
    for (const model of page.data)
      if (!model.lifecycle || model.lifecycle === 'active')
        found.push({ id: model.id, name: model.display_name || model.id, maxTokens: model.max_tokens ?? null, adaptive: !!model.capabilities?.thinking?.types?.adaptive?.supported, compacts: !!model.capabilities?.context_management?.compact_20260112?.supported })
    return (modelList = { models: found })
  } catch (error) {
    return { models: [], error: classify(error) }
  }
}

/** One real call per credential, and what it said: how many models, which account, how many tools; a failure as a sentence with the reason. */
export async function check(kind: 'claude' | 'github' | 'mcp', server?: McpServer): Promise<Checked> {
  if (kind === 'mcp') {
    if (!server) return { ok: false, detail: '', said: { key: 'assistant.check.failed.error', args: [''] } }
    const made = await mcpCheck(server)
    return made.ok ? made : { ...made, said: { key: 'assistant.check.failed.mcp', args: [made.detail] } }
  }
  if (kind === 'claude') {
    const list = await models()
    return list.error ? { ok: false, detail: list.error.text, said: { key: `assistant.check.failed.${list.error.kind}`, args: [list.error.text] } } : { ok: true, detail: String(list.models.length) }
  }
  const token = await githubToken()
  if (!token) return { ok: false, detail: '', said: { key: 'assistant.check.failed.no_key', args: [''] } }
  try {
    const me = await githubCall(token, 'GET', '/user')
    return { ok: true, detail: me.login }
  } catch (error) {
    const said = saidOf(error)
    return { ok: false, detail: said.args[0] ?? '', said }
  }
}

/** What went wrong, by the SDK's own typed errors, as a kind the screen has a text for and the server's detail. */
export function classify(error: unknown): { kind: NoticeKind; text: string } {
  const body = (error as { error?: { error?: { message?: string } } })?.error?.error?.message
  const text = body ?? String((error as Error)?.message ?? error)
  if (error instanceof Anthropic.APIUserAbortError) return { kind: 'stopped', text: '' }
  if (error instanceof Anthropic.AuthenticationError) return { kind: 'auth', text }
  if (error instanceof Anthropic.PermissionDeniedError) return { kind: 'permission', text }
  if (error instanceof Anthropic.NotFoundError) return { kind: 'not_found', text }
  if (error instanceof Anthropic.RateLimitError) return { kind: 'rate_limit', text }
  if (error instanceof Anthropic.BadRequestError) return { kind: /credit|billing/i.test(text) ? 'billing' : 'bad_request', text }
  if (error instanceof Anthropic.APIConnectionError) return { kind: 'network', text }
  if (error instanceof Anthropic.APIError) return { kind: error.status === 402 ? 'billing' : error.status === 529 ? 'overloaded' : 'error', text }
  return { kind: 'error', text }
}

// ---------------------------------------------------------------------------------------------------------------------------------- what the model sees

/** The stable prefix: the same bytes every request while the settings stay the same. Today's date and what is open come with the question instead. */
function systemText(grounding: Grounding): string {
  const language = grounding.language
  const parts = [say('assistant.desktop.prompt.identity', language)]
  if (grounding.role.trim()) parts.push(say('assistant.desktop.prompt.role', language, grounding.role.trim()))
  if (grounding.tone.trim()) parts.push(say('assistant.desktop.prompt.tone', language, grounding.tone.trim()))
  parts.push(say('assistant.desktop.prompt.language', language, say(language === 'en' ? 'assistant.desktop.language.en' : 'assistant.desktop.language.de', language)))
  parts.push(say('assistant.desktop.prompt.foreign', language), say('assistant.desktop.prompt.tools', language), say('assistant.desktop.prompt.style', language))
  if (grounding.repositories.length) parts.push(say('assistant.desktop.prompt.repositories', language, grounding.repositories.join(', ')))
  return parts.join('\n\n')
}

/** What changes with every question: the day, the area and what is open in it, who asks, what was mentioned (with the keys the tools take). */
function contextText(grounding: Grounding, mentions: Send['mentions']): string {
  const language = grounding.language
  const lines = [say('assistant.desktop.context.today', language, new Date().toLocaleDateString(language === 'en' ? 'en-GB' : 'de-DE', { dateStyle: 'full' })), say('assistant.desktop.context.area', language, grounding.area)]
  if (grounding.profile.name) lines.push(say('assistant.desktop.context.user', language, grounding.profile.name, grounding.profile.role))
  if (grounding.company) lines.push(say('assistant.desktop.context.company', language, grounding.company))
  // The packs in use come with the question, not in the cached prefix: they change when a dataset takes another pack.
  const used = [...new Set(stash.listDatasets().flatMap((dataset) => dataset.packs))]
  const titles = stash.packs().filter((pack) => used.includes(pack.id)).map((pack) => pack.title)
  if (titles.length) lines.push(say('assistant.desktop.prompt.packs', language, titles.join(', ')))
  const all = [...(grounding.selection ? [grounding.selection] : []), ...mentions]
  if (all.length) {
    lines.push(say('assistant.desktop.context.mentions', language))
    for (const mention of all) lines.push(`- ${mention.kind}: ${foreign('mention', `${mention.name} (key: ${mention.key}${mention.sub ? `, ${mention.sub}` : ''})`)}`)
  }
  return lines.join('\n')
}

/** A user message of a turn: its context, the attachments and the question. Attachments stay on disk and are resolved when a request is made. */
function userMessage(turn: Turn, context: string) {
  return {
    role: 'user',
    content: [
      { type: 'text', text: context },
      ...turn.attachments.map((file) => ({ type: 'text', text: '', __attachment: file })),
      { type: 'text', text: turn.text },
    ],
  }
}

const TEXTUAL = /^(text\/|application\/(json|xml|x-yaml|yaml|csv))|\.(txt|md|csv|json|xml|yaml|yml|html|css|js|ts|tsx|swift|py)$/i

const IMAGE = /^image\/(png|jpe?g|gif|webp)$/

/** Uploads each picture or PDF of a message once through the Files API and keeps its id with the attachment, so a later request names it instead of sending its bytes again.
 * A file that cannot be uploaded stays inline. */
async function uploaded(client: Client, conversation: string, message: any) {
  if (!Array.isArray(message.content)) return
  for (const block of message.content) {
    const file = block.__attachment as { id: string; name: string; type: string; size: number; fileId?: string } | undefined
    if (!file || file.fileId || !(IMAGE.test(file.type) || file.type === 'application/pdf')) continue
    try {
      const bytes = fs.readFileSync(attachedFile(conversation, file.id, file.name))
      const made = await (client as Anthropic).files.upload({ file: await toFile(bytes, file.name, { type: file.type === 'image/jpg' ? 'image/jpeg' : file.type }) })
      file.fileId = made.id
    } catch { /* it goes inline below */ }
  }
}

/** Replaces the attachment markers of a message by what the API takes: a file id, or the bytes when there is none, or the text of the file. */
function resolved(conversation: string, message: any): any {
  if (!Array.isArray(message.content)) return message
  return {
    ...message,
    content: message.content.map((block: any) => {
      if (!block.__attachment) return block
      const file = block.__attachment as { id: string; name: string; type: string; size: number; fileId?: string }
      const type = file.type === 'image/jpg' ? 'image/jpeg' : file.type
      if (file.fileId) return IMAGE.test(file.type) ? { type: 'image', source: { type: 'file', file_id: file.fileId } } : { type: 'document', source: { type: 'file', file_id: file.fileId }, title: file.name }
      let bytes: Buffer
      try { bytes = fs.readFileSync(attachedFile(conversation, file.id, file.name)) } catch { return { type: 'text', text: `[attachment ${file.name} is no longer on disk]` } }
      if (IMAGE.test(file.type)) return { type: 'image', source: { type: 'base64', media_type: type, data: bytes.toString('base64') } }
      if (file.type === 'application/pdf') return { type: 'document', source: { type: 'base64', media_type: 'application/pdf', data: bytes.toString('base64') }, title: file.name }
      if (TEXTUAL.test(file.type) || TEXTUAL.test(file.name)) return { type: 'text', text: foreign(`file ${file.name}`, bytes.toString('utf8')) }
      return { type: 'text', text: `[attachment ${file.name} (${file.type || 'unknown type'}, ${file.size} bytes) cannot be read as text]` }
    }),
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- turns

type Running = { abort: AbortController; conversation: string; turn: string }
const running = new Map<string, Running>()
const deciding = new Map<string, (accept: boolean) => void>()
const undoing = new Map<string, () => Promise<Said>>()
const acting = new Map<string, (answer: { value?: unknown; error?: string; said?: Said }) => void>()
let counter = 0

const isRunning = (conversation: string) => [...running.values()].some((entry) => entry.conversation === conversation)
export const list = () => listConversations(isRunning)
export const read = (id: string): Conversation | undefined => viewConversation(id)

export function install(handle: (channel: string, work: (event: Electron.IpcMainInvokeEvent, ...args: any[]) => unknown) => void) {
  handle('assistantSend', (event, input: Send) => send(event.sender, input))
  handle('assistantStop', (_event, conversation: string) => stop(conversation))
  handle('assistantDecide', (_event, card: string, accept: boolean) => { deciding.get(card)?.(accept); return true })
  handle('assistantUndo', async (_event, conversation: string, card: string) => undo(conversation, card))
  handle('assistantModels', () => models(true))
  handle('assistantKeyState', () => keyState())
  handle('assistantSetKey', (_event, kind: KeyKind, value: string) => {
    const done = setKey(kind, value)
    if (kind === 'claude') modelList = undefined
    return done
  })
  handle('assistantCheck', (_event, kind: 'claude' | 'github' | 'mcp', server?: McpServer) => check(kind, server))
  handle('assistantList', () => list())
  handle('assistantIssues', async (_event, repo: string) => {
    const token = await githubToken()
    return token ? (await listIssues(token, repo, {})).map((issue) => ({ number: issue.number, title: issue.title })) : []
  })
  handle('assistantRead', (_event, id: string) => read(id))
  handle('assistantChange', (_event, id: string, edit: { title?: string; pinned?: boolean }) => { changeConversation(id, edit); return true })
  handle('assistantRemove', (_event, id: string) => { stop(id); removeConversation(id); return true })
  // The renderer's answer to a request of the main process (a drawing, an opened area, an edit of a work).
  handle('assistantActed', (_event, id: string, answer: { value?: unknown; error?: string; said?: Said }) => { acting.get(id)?.(answer); acting.delete(id); return true })
  // The servers of the settings connect once, now, in the background.
  void mcpTools(new AbortController().signal).catch(() => undefined)
  app.on('before-quit', () => closeMcp())
}

function stop(conversation: string) {
  for (const entry of running.values()) if (entry.conversation === conversation) entry.abort.abort()
}

async function undo(conversation: string, card: string): Promise<{ said: Said; error?: boolean }> {
  const how = undoing.get(card)
  if (!how) return { said: { key: 'assistant.undo.failed', args: [] }, error: true }
  undoing.delete(card)
  try {
    const said = await how()
    const stored = getConversation(conversation)
    if (stored) {
      for (const turn of stored.turns) turn.blocks = turn.blocks.map((block) => (block.type === 'card' && block.id === card ? { ...block, state: 'declined' as const, undo: false, result: said } : block))
      writeConversation(stored)
    }
    return { said }
  } catch (error) {
    return { said: saidOf(error), error: true }
  }
}

async function send(sender: WebContents, input: Send): Promise<{ conversation: string; turn: string }> {
  const now = Date.now()
  const stored = (input.conversation && getConversation(input.conversation)) || createConversation(randomUUID().slice(0, 8), input.text.split('\n')[0].trim().slice(0, 60) || '…', input.grounding.area, now)
  const turn: Turn = {
    id: randomUUID().slice(0, 8), at: now, text: input.text, mentions: input.mentions, area: input.grounding.area, blocks: [], status: 'running', attachments: [],
  }
  for (const file of input.attachments) {
    const ref = { id: randomUUID().slice(0, 8), name: file.name, type: file.type, size: file.bytes.length }
    attachFile(stored.id, ref.id, file.name, file.bytes)
    turn.attachments.push(ref)
  }
  stored.turns.push(turn)
  stored.updated = now
  stored.mentions = [...stored.mentions.filter((have) => !input.mentions.some((mention) => mention.kind === have.kind && mention.key === have.key)), ...input.mentions]
  stored.wire[turn.id] = [userMessage(turn, contextText(input.grounding, input.mentions))]
  writeConversation(stored)
  const abort = new AbortController()
  running.set(turn.id, { abort, conversation: stored.id, turn: turn.id })
  void run(sender, stored, turn, input.grounding, abort).finally(() => {
    running.delete(turn.id)
    if (!isRunning(stored.id)) releaseConversation(stored.id)
  })
  return { conversation: stored.id, turn: turn.id }
}

const secondsSince = (from: number) => Math.round((Date.now() - from) / 100) / 10

async function run(sender: WebContents, stored: Stored, turn: Turn, grounding: Grounding, abort: AbortController) {
  const language = grounding.language
  let status: TurnStatus = 'running'
  const emit = (event: AssistantEvent) => {
    turn.blocks = fold(turn.blocks, event)
    if (!sender.isDestroyed()) sender.send('assistant:event', { conversation: stored.id, turn: turn.id, event })
  }
  const block = (made: Block) => emit({ type: 'block', block: made })
  const id = () => `${turn.id}-${(++counter).toString(36)}`
  const notice = (kind: NoticeKind, text = '') => block({ type: 'notice', id: id(), kind, text })
  const save = () => { stored.updated = Date.now(); writeConversation(stored) }
  const wire = stored.wire[turn.id]
  // What this turn has read from outside. Once it is not empty, a change shows its card first and names the source (assistant_changes.changing).
  const taint: SourceRef[] = []
  if (turn.attachments.length) taint.push({ kind: 'file', label: turn.attachments.map((file) => file.name).join(', ') })
  const reading = (outcome: Outcome, tool: string) => {
    for (const [, name] of outcome.text.matchAll(/<foreign source="([^"]*)">/g))
      if (TAINTING.test(name)) taint.push(outcome.sources?.find((source) => source.kind !== 'web' || tool.startsWith('mcp')) ?? { kind: 'web', label: name.replace(/^mcp:/, '') })
  }

  try {
    const client = await clientFor()
    if (!client) {
      notice('no_key')
      status = 'failed'
      return
    }
    const known = await models()
    const model = known.models.find((entry) => entry.id === grounding.model) ?? known.models.find((entry) => entry.id === DEFAULT_MODEL) ?? known.models[0]
    if (!model) {
      const why = known.error ?? { kind: 'not_found' as NoticeKind, text: '' }
      notice(why.kind, why.text)
      status = 'failed'
      return
    }
    turn.model = model.id

    const all = [...readTools, ...writes, ...actionTools, ...estimateTools, ...(await connectorTools()), ...(await mcpTools(abort.signal))].sort((a, b) => a.name.localeCompare(b.name))
    const definitions = [
      ...all.map((tool) => ({ name: tool.name, description: tool.description, input_schema: tool.schema as { type: 'object' }, eager_input_streaming: true })),
      { type: 'web_search_20260209', name: 'web_search' },
      { type: 'web_fetch_20260209', name: 'web_fetch' },
    ]
    const system = [{ type: 'text', text: systemText(grounding), cache_control: { type: 'ephemeral' } }]
    const context: Context = {
      conversation: stored.id, grounding, signal: abort.signal, sender, emit: block, id, token: githubToken,
      decide: (card) => new Promise<boolean>((resolve) => {
        deciding.set(card.id, (accept) => { deciding.delete(card.id); resolve(accept) })
        abort.signal.addEventListener('abort', () => { if (deciding.delete(card.id)) resolve(false) }, { once: true })
      }),
      undoWith: (card, how) => void undoing.set(card, how),
      tainted: () => taint[0],
      act: (kind, args) => new Promise((resolve, reject) => {
        const request = `act-${process.pid}-${++counter}`
        abort.signal.addEventListener('abort', () => { acting.delete(request); reject(new Error('stopped')) }, { once: true })
        acting.set(request, (answer) => (answer.error ? reject(answer.said ? new SaidError(answer.said) : new Error(answer.error)) : resolve(answer.value)))
        sender.send('assistant:act', { id: request, kind, args })
      }),
    }

    const history = async () => {
      for (const past of stored.turns) for (const message of stored.wire[past.id] ?? []) await uploaded(client, stored.id, message)
      return stored.turns.flatMap((past) => (stored.wire[past.id] ?? []).map((message) => resolved(stored.id, message)))
    }
    let finished = false
    while (!finished) {
      // A locked app holds its turns between the model's steps.
      await lock.whenOpen()
      const messages = await history()
      const stream = (client as Anthropic).beta.messages.stream(
        {
          model: model.id,
          betas: ['files-api-2025-04-14', ...(stored.compact ? ['compact-2026-01-12'] : [])],
          cache_control: { type: 'ephemeral' },
          ...(stored.compact ? { context_management: { edits: [{ type: 'compact_20260112' }] } } : {}),
          max_tokens: model.maxTokens ?? 64000,
          ...(model.adaptive ? { thinking: { type: 'adaptive', display: 'summarized' } } : {}),
          system,
          tools: definitions,
          messages,
        } as never,
        { signal: abort.signal },
      )
      const open = new Map<number, { id: string; type: string; json: string; started: number; call?: string; name?: string }>()
      const steps = new Map<string, { id: string; started: number; tool: string }>()
      for await (const event of stream as AsyncIterable<any>) {
        if (event.type === 'content_block_start') {
          const start = event.content_block
          const mine = { id: id(), type: start.type as string, json: '', started: Date.now(), call: start.id as string | undefined, name: start.name as string | undefined }
          open.set(event.index, mine)
          if (start.type === 'thinking') block({ type: 'thinking', id: mine.id, text: '', live: true })
          else if (start.type === 'text') block({ type: 'text', id: mine.id, text: '' })
          else if (start.type === 'tool_use' || start.type === 'server_tool_use') {
            block({ type: 'step', id: mine.id, tool: start.name, label: '', state: 'running' })
            steps.set(start.id, { id: mine.id, started: mine.started, tool: start.name })
          } else if (start.type === 'web_search_tool_result' || start.type === 'web_fetch_tool_result') {
            const step = steps.get(start.tool_use_id)
            const content = start.content
            const failed = !Array.isArray(content) && content?.type?.endsWith('_error')
            if (!failed) taint.push({ kind: 'web', label: current(turn, step?.id ?? '') || hostOf(String(content?.url ?? '')) || 'web' })
            if (step) block({ type: 'step', id: step.id, tool: step.tool, label: current(turn, step.id), state: failed ? 'failed' : 'done', seconds: secondsSince(step.started), fail: failed ? { key: 'assistant.fail.web', args: [String(content.error_code)] } : undefined, ...(start.type === 'web_fetch_tool_result' && !failed ? { source: { kind: 'web', label: content.content?.title || content.url, url: content.url } as SourceRef } : {}) })
            if (start.type === 'web_search_tool_result' && Array.isArray(content))
              block({ type: 'search', id: id(), query: current(turn, step?.id ?? ''), hits: content.map((hit: any) => ({ url: hit.url, title: hit.title, site: hostOf(hit.url), age: hit.page_age ?? undefined })) })
          }
        } else if (event.type === 'content_block_delta') {
          const mine = open.get(event.index)
          if (!mine) continue
          if (event.delta.type === 'thinking_delta') emit({ type: 'delta', id: mine.id, text: event.delta.thinking })
          else if (event.delta.type === 'text_delta') emit({ type: 'delta', id: mine.id, text: event.delta.text })
          else if (event.delta.type === 'input_json_delta') mine.json += event.delta.partial_json
        } else if (event.type === 'content_block_stop') {
          const mine = open.get(event.index)
          if (!mine) continue
          if (mine.type === 'thinking') block({ ...(turn.blocks.find((entry) => entry.id === mine.id) as Extract<Block, { type: 'thinking' }>), live: false })
          if (mine.type === 'tool_use' || mine.type === 'server_tool_use') {
            let input: any = {}
            try { input = mine.json ? JSON.parse(mine.json) : {} } catch { /* a cut-off input is reported when the tool is called */ }
            const label = mine.type === 'server_tool_use' ? String(input.query ?? input.url ?? '') : (all.find((tool) => tool.name === mine.name)?.subject(input) ?? '')
            block({ type: 'step', id: mine.id, tool: mine.name!, label, state: 'running' })
          }
        }
      }
      const message = await (stream as { finalMessage: () => Promise<any> }).finalMessage()
      if (message.usage) turn.usage = { input: (turn.usage?.input ?? 0) + (message.usage.input_tokens ?? 0), output: (turn.usage?.output ?? 0) + (message.usage.output_tokens ?? 0), cacheRead: (turn.usage?.cacheRead ?? 0) + (message.usage.cache_read_input_tokens ?? 0), cacheWrite: (turn.usage?.cacheWrite ?? 0) + (message.usage.cache_creation_input_tokens ?? 0) }

      // Sources the text cites.
      message.content.forEach((part: any, index: number) => {
        const mine = open.get(index)
        if (part.type !== 'text' || !part.citations?.length || !mine) return
        const sources: SourceRef[] = []
        for (const citation of part.citations)
          if (citation.url && !sources.some((have) => have.url === citation.url)) sources.push({ kind: 'web', label: citation.title || hostOf(citation.url), url: citation.url })
        const shown = turn.blocks.find((entry) => entry.id === mine.id)
        if (shown?.type === 'text') block({ ...shown, sources })
      })

      const reason: string = message.stop_reason
      if (reason === 'refusal') {
        notice('refusal', message.stop_details?.explanation ?? '')
        status = 'refused'
        break
      }
      // A turn cut off at the limit may hold a tool call that was never finished: such a call is not kept, and not run.
      if (reason === 'model_context_window_exceeded' && !stored.compact && model.compacts) {
        // The conversation outgrew the window: the server compacts its earlier turns from now on, and this request is made again.
        stored.compact = true
        save()
        continue
      }
      const calls = message.content.filter((part: any) => part.type === 'tool_use')
      const kept = reason === 'max_tokens' ? message.content.filter((part: any) => part.type !== 'tool_use') : message.content
      if (kept.length) wire.push({ role: 'assistant', content: kept })
      if (reason === 'max_tokens') {
        notice('max_tokens')
        block({ type: 'suggestions', id: id(), items: [say('assistant.desktop.continue', language)] })
        status = 'max_tokens'
        break
      }
      if (reason === 'model_context_window_exceeded') {
        notice('context_full')
        status = 'failed'
        break
      }
      if (reason === 'pause_turn') { save(); continue }
      if (reason !== 'tool_use' || !calls.length) {
        finished = true
        break
      }

      const results = await Promise.all(
        calls.map(async (call: any) => {
          const tool = all.find((entry) => entry.name === call.name)
          const step = steps.get(call.id)!
          const started = step?.started ?? Date.now()
          const settle = (state: 'done' | 'failed', sources?: SourceRef[], fail?: Said) => block({ type: 'step', id: step.id, tool: call.name, label: current(turn, step.id), state, seconds: secondsSince(started), sources, source: sources?.[0], fail })
          if (!tool) { settle('failed', undefined, { key: 'assistant.fail.unknownTool', args: [call.name] }); return { type: 'tool_result', tool_use_id: call.id, is_error: true, content: `No tool named ${call.name}.` } }
          const problems = checkToolInput(tool, call.input)
          if (problems.length) {
            settle('failed', undefined, { key: 'assistant.fail.invalid', args: [problems.join('; ')] })
            return { type: 'tool_result', tool_use_id: call.id, is_error: true, content: `The input is not valid: ${problems.join('; ')}. Input was: ${JSON.stringify(call.input)}` }
          }
          try {
            // A locked app holds its tools.
            await lock.whenOpen()
            const outcome = await tool.run(call.input, context)
            reading(outcome, call.name)
            settle(outcome.error ? 'failed' : 'done', outcome.sources, outcome.error ? (outcome.said ?? { key: 'assistant.fail.other', args: [outcome.text.slice(0, 200)] }) : undefined)
            return { type: 'tool_result', tool_use_id: call.id, ...(outcome.error ? { is_error: true } : {}), content: outcome.text }
          } catch (error) {
            const why = String((error as Error).message ?? error)
            settle('failed', undefined, saidOf(error))
            return { type: 'tool_result', tool_use_id: call.id, is_error: true, content: why }
          }
        }),
      )
      wire.push({ role: 'user', content: results })
      save()
      if (abort.signal.aborted) throw new Anthropic.APIUserAbortError()
    }

    // The next steps the answer ends with become buttons.
    const last = [...turn.blocks].reverse().find((entry) => entry.type === 'text')
    if (finished && last?.type === 'text') {
      const taken = takeSuggestions(last.text)
      // A turn that read foreign text offers no buttons: what it wrote there could have put the words in the answer.
      if (taint.length) block({ ...last, text: taken.text })
      else if (taken.items.length) {
        block({ ...last, text: taken.text })
        block({ type: 'suggestions', id: id(), items: taken.items })
      }
    }
    if (status === 'running') status = 'complete'
  } catch (error) {
    const why = classify(error)
    if (why.kind === 'stopped' || abort.signal.aborted) {
      notice('stopped')
      status = 'stopped'
      // What was open at the stop is settled: a card nobody answered is declined.
      turn.blocks = turn.blocks.map((entry) => (entry.type === 'card' && entry.state === 'pending' ? { ...entry, state: 'declined' as const } : entry.type === 'step' && entry.state === 'running' ? { ...entry, state: 'failed' as const } : entry))
    } else {
      notice(why.kind, why.text)
      status = 'failed'
    }
  } finally {
    turn.status = status === 'running' ? 'failed' : status
    // The model's part of a turn that stopped in the middle must not end on a call nobody answered: the next request would be refused.
    const tail = wire.at(-1) as { role: string; content: { type: string }[] } | undefined
    if (tail?.role === 'assistant' && Array.isArray(tail.content) && tail.content.some((part) => part.type === 'tool_use' || part.type === 'server_tool_use' && part === tail.content.at(-1))) wire.pop()
    // A step that never ran (its call was cut off or the turn stopped) is not left looking busy.
    for (const open of turn.blocks) if (open.type === 'step' && open.state === 'running') block({ ...open, state: 'failed' })
    emit({ type: 'end', status: turn.status })
    save()
  }
}

/** The text of a step's label as it stands now. */
const current = (turn: Turn, stepId: string) => {
  const found = turn.blocks.find((entry) => entry.id === stepId)
  return found?.type === 'step' ? found.label : ''
}
/** The kinds of foreign text that can steer a change: what other people wrote (mail, issues, files, tasks, calendar and contact entries, the answers of other servers). */
const TAINTING = /^(mail|github|project file|file |calendar|contacts|clickup|airtable|mcp:)/
const hostOf = (url: string) => { try { return new URL(url).host.replace(/^www\./, '') } catch { return url } }

// ======== A stand-in for the Anthropic client ========

// A stand-in for the Anthropic client at the SDK's boundary, for checks without a key: ALFA_ASSISTANT_STUB names a JSON script of rounds, each the
// content blocks the model would answer with. The stub turns them into the stream events the API sends (message_start, content_block_start, deltas,
// content_block_stop, message_delta, message_stop) and the final message, so the loop under test is the real one. It also writes every request it got to
// the script's `log` file, so a check can read what the loop sent (tools, system, cache markers).

type Round = { content: any[]; stop_reason: string; stop_details?: unknown; error?: { status: number; message: string } }
type Script = { models?: any[]; rounds: Round[]; log?: string; githubToken?: string; delay?: number }

const chunks = (text: string, size = 24) => (text.match(new RegExp(`[\\s\\S]{1,${size}}`, 'g')) ?? [])

export function stubClient(file: string) {
  const script = JSON.parse(fs.readFileSync(file, 'utf8')) as Script
  let round = 0
  const log = (entry: unknown) => script.log && fs.appendFileSync(script.log, JSON.stringify(entry) + '\n')
  const pause = (ms = script.delay ?? 12) => new Promise((resolve) => setTimeout(resolve, ms))

  async function* events(made: Round): AsyncGenerator<any> {
    yield { type: 'message_start', message: { id: 'msg_stub', type: 'message', role: 'assistant', model: 'stub', content: [], stop_reason: null, usage: { input_tokens: 10, output_tokens: 0 } } }
    for (const [index, block] of made.content.entries()) {
      if (block.type === 'text') {
        yield { type: 'content_block_start', index, content_block: { type: 'text', text: '' } }
        for (const piece of chunks(block.text)) { await pause(); yield { type: 'content_block_delta', index, delta: { type: 'text_delta', text: piece } } }
      } else if (block.type === 'thinking') {
        yield { type: 'content_block_start', index, content_block: { type: 'thinking', thinking: '', signature: '' } }
        for (const piece of chunks(block.thinking)) { await pause(); yield { type: 'content_block_delta', index, delta: { type: 'thinking_delta', thinking: piece } } }
        yield { type: 'content_block_delta', index, delta: { type: 'signature_delta', signature: 'sig' } }
      } else if (block.type === 'tool_use' || block.type === 'server_tool_use') {
        yield { type: 'content_block_start', index, content_block: { ...block, input: {} } }
        for (const piece of chunks(JSON.stringify(block.input ?? {}), 16)) { await pause(4); yield { type: 'content_block_delta', index, delta: { type: 'input_json_delta', partial_json: piece } } }
      } else yield { type: 'content_block_start', index, content_block: block }
      yield { type: 'content_block_stop', index }
    }
    yield { type: 'message_delta', delta: { stop_reason: made.stop_reason, stop_details: made.stop_details ?? null }, usage: { output_tokens: 20 } }
    yield { type: 'message_stop' }
  }

  const messages = {
    stream(params: unknown, options?: { signal?: AbortSignal }) {
        const made = script.rounds[Math.min(round++, script.rounds.length - 1)]
        log({ round: round - 1, params })
        const generator = events(made)
        const final = {
          id: 'msg_stub', type: 'message', role: 'assistant', model: 'stub', content: made.content, stop_reason: made.stop_reason, stop_details: made.stop_details ?? null,
          usage: { input_tokens: 10, output_tokens: 20, cache_read_input_tokens: round > 1 ? 8 : 0, cache_creation_input_tokens: round > 1 ? 0 : 8 },
        }
        const failure = made.error
        return {
          async *[Symbol.asyncIterator]() {
            if (failure) throw Anthropic.APIError.generate(failure.status, { type: 'error', error: { type: 'stub', message: failure.message } }, failure.message, new Headers())
            for await (const event of generator) {
              if (options?.signal?.aborted) throw Object.assign(new Error('aborted'), { aborted: true })
              yield event
            }
          },
          finalMessage: async () => final,
        }
      },
  }
  let uploads = 0
  return {
    githubToken: script.githubToken,
    models: {
      list: async () => ({ data: script.models ?? [{ id: 'claude-opus-5-5', display_name: 'Claude Opus 5.5', max_tokens: 64000, lifecycle: 'active', capabilities: { thinking: { supported: true, types: { adaptive: { supported: true } } }, context_management: { compact_20260112: { supported: true } } } }] }),
    },
    // The loop streams through the beta namespace (Files API references, compaction); both names reach the same script.
    messages,
    beta: { messages },
    files: { upload: async (params: { file: { name?: string } }) => { log({ upload: params.file?.name }); return { id: `file_stub_${++uploads}` } } },
  }
}
