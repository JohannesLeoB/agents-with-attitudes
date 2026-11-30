// What the main process and the renderer share about the assistant: the blocks of a conversation, the events that build them, and what
// the evidence at the foot of an answer is made of. The main process runs the turns and keeps the conversations; the renderer only
// folds the events into blocks (`fold`), so a live turn, a stored one and the browser's sample replay are all shown by the same code.

/** Where a thing the assistant read, changed or found lives: an area of the app (a click opens it at that entry), the web or a file. */
export type SourceRef = {
  kind: 'stash' | 'projects' | 'mail' | 'knowledge' | 'draws' | 'github' | 'web' | 'file'
  label: string
  /** The entry in its area: a stash dataset and position, a project id, a mail inlet and id, an atom key, a work name. */
  key?: string
  /** Second part of a key (the position in a stash dataset, the mail id). */
  sub?: string
  url?: string
}

export type Mention = { kind: 'project' | 'dataset' | 'item' | 'work' | 'issue' | 'mail' | 'file'; key: string; sub?: string; name: string; detail?: string }
export type AttachmentRef = { id: string; name: string; type: string; size: number }

export type SearchHit = { url: string; title: string; site: string; age?: string }
export type DiffFile = { path: string; before: string; after: string; created?: boolean }
export type CardRow = { label: string; value: string }
export type CardState = 'pending' | 'confirmed' | 'declined' | 'failed' | 'unchanged'
/** A sentence the user reads: a text key of Resources and its values. */
export type Said = { key: string; args: string[] }
/** Why a turn did not end the way an answer does. Each has its own text; `text` of the notice adds what the server said. */
export type NoticeKind =
  | 'refusal' | 'max_tokens' | 'context_full' | 'paused' | 'stopped' | 'interrupted'
  | 'no_key' | 'auth' | 'permission' | 'billing' | 'rate_limit' | 'overloaded' | 'network' | 'bad_request' | 'not_found' | 'error'

/** One piece of an answer, in the order it was made. A block with an id already in the list replaces it. */
export type Block =
  | { type: 'text'; id: string; text: string; sources?: SourceRef[] }
  | { type: 'thinking'; id: string; text: string; live: boolean }
  | { type: 'step'; id: string; tool: string; label: string; state: 'running' | 'done' | 'failed'; seconds?: number; source?: SourceRef; sources?: SourceRef[]; fail?: Said }
  | { type: 'search'; id: string; query: string; hits: SearchHit[] }
  | { type: 'image'; id: string; name: string; path: string; alt?: string }
  | { type: 'file'; id: string; name: string; path: string; size: number; mime: string }
  | { type: 'code'; id: string; title?: string; language: string; text: string }
  | { type: 'card'; id: string; tool: string; title: string; summary?: string; rows: CardRow[]; diff?: DiffFile[]; state: CardState; result?: Said; link?: string; undo?: boolean; /** The foreign source the turn read before this change: the card asks first because of it. */ from?: SourceRef }
  | { type: 'issue'; id: string; repo: string; number: number; title: string; state: string; author?: string; labels: string[]; body?: string; url: string; comments?: number }
  | { type: 'pull'; id: string; repo: string; number: number; title: string; branch: string; base: string; state: string; url: string; files: number; additions: number; deletions: number }
  | { type: 'suggestions'; id: string; items: string[] }
  | { type: 'notice'; id: string; kind: NoticeKind; text: string }

export type TurnStatus = 'running' | 'complete' | 'stopped' | 'refused' | 'max_tokens' | 'paused' | 'failed'

export type AssistantEvent =
  | { type: 'block'; block: Block }
  | { type: 'delta'; id: string; text: string }
  | { type: 'end'; status: TurnStatus }

/** The envelope the main process sends: which turn of which conversation an event belongs to. */
export type Envelope = { conversation: string; turn: string; event: AssistantEvent }

export type Turn = {
  id: string
  at: number
  text: string
  mentions: Mention[]
  attachments: AttachmentRef[]
  /** The area the user was in, for the conversation's list. */
  area: string
  blocks: Block[]
  status: TurnStatus
  model?: string
  usage?: { input: number; output: number; cacheRead: number; cacheWrite: number }
}

export type ConversationSummary = { id: string; title: string; created: number; updated: number; pinned: boolean; area: string; preview: string; turns: number; running: boolean }
export type Conversation = Omit<ConversationSummary, 'preview' | 'turns' | 'running'> & { mentions: Mention[]; turns: Turn[] }

export type ModelEntry = { id: string; name: string; maxTokens: number | null; adaptive: boolean; /** The server can compact a conversation that outgrows the window. */ compacts?: boolean }
/** A key the user entered: the Claude key, the GitHub token, or the token of one MCP server (`mcp:<server id>`). */
export type KeyKind = 'claude' | 'github' | `mcp:${string}`
/** Where a key is kept, never the key itself. */
export type KeyState = { claude: 'app' | 'keychain' | 'environment' | 'none'; github: 'app' | 'none'; mcp: Record<string, boolean>; protected: boolean }
/** One MCP server the user connected: a web address or a local command. Its token is a key of its own. */
export type McpServer = { id: string; name: string; transport: 'http' | 'stdio'; url: string; command: string; args: string[]; /** "nur lesend": the user says this server's tools only read. Without it every tool of the server counts as a change. */ readOnly?: boolean }
/** What a check of a credential found: one real call and its outcome. */
export type Checked = { ok: boolean; detail: string; said?: Said }

/** What the renderer hands with a question: where the user is and what the settings say. Grounding, not instruction. */
export type Grounding = {
  area: string
  /** The thing open in the area, as the area names it. */
  selection?: { kind: Mention['kind']; key: string; sub?: string; name: string }
  rules?: unknown
  role: string
  tone: string
  repositories: string[]
  model: string
  profile: { name: string; role: string }
  company: string
  language: 'de' | 'en'
  /** Settings > Assistent "Vor Änderungen fragen": a tool that changes something shows its card first. Off, it acts and the card is the record. */
  ask: boolean
}

export type Send = { conversation: string | null; text: string; mentions: Mention[]; attachments: { name: string; type: string; bytes: Uint8Array }[]; grounding: Grounding }

/** Upserts a block by id. */
const put = (blocks: Block[], block: Block): Block[] => {
  const at = blocks.findIndex((existing) => existing.id === block.id)
  return at < 0 ? [...blocks, block] : blocks.map((existing, index) => (index === at ? block : existing))
}

/** Folds one event into the blocks of a turn. */
export function fold(blocks: Block[], event: AssistantEvent): Block[] {
  if (event.type === 'block') return put(blocks, event.block)
  if (event.type === 'delta')
    return blocks.map((block) => (block.id === event.id && (block.type === 'text' || block.type === 'thinking') ? { ...block, text: block.text + event.text } : block))
  return blocks.map((block) => (block.type === 'thinking' && block.live ? { ...block, live: false } : block))
}

/** What the evidence at the foot of an answer shows: read, changed and failed, each thing once. */
export type Evidence = { read: SourceRef[]; changed: { id: string; title: string; link?: string }[]; failed: { id: string; title: string; reason?: Said }[] }

const sameSource = (a: SourceRef, b: SourceRef) => a.kind === b.kind && (a.key ?? a.url ?? a.label) === (b.key ?? b.url ?? b.label) && (a.sub ?? '') === (b.sub ?? '')

export function evidence(turns: Turn[]): Evidence {
  const read: SourceRef[] = []
  const changed = new Map<string, { id: string; title: string; link?: string }>()
  const failed = new Map<string, { id: string; title: string; reason?: Said }>()
  for (const turn of turns)
    for (const block of turn.blocks) {
      if (block.type === 'step') {
        for (const source of block.sources ?? (block.source ? [block.source] : []))
          // A source with no entry behind it (a search across an area) names nothing to open.
          if (block.state === 'done' && (source.key || source.url) && !read.some((have) => sameSource(have, source))) read.push(source)
        if (block.state === 'failed') failed.set(`${block.tool}:${block.label}`, { id: block.id, title: block.label, reason: block.fail })
      } else if (block.type === 'card') {
        if (block.state === 'confirmed') changed.set(block.title, { id: block.id, title: block.title, link: block.link })
        if (block.state === 'failed') failed.set(`${block.tool}:${block.title}`, { id: block.id, title: block.title, reason: block.result })
      } else if (block.type === 'text') {
        for (const source of block.sources ?? []) if (!read.some((have) => sameSource(have, source))) read.push(source)
      }
    }
  return { read, changed: [...changed.values()], failed: [...failed.values()] }
}

/** The answer's own next steps: lines at the very end that start with ">> ". They leave the text and become buttons. */
export function takeSuggestions(text: string): { text: string; items: string[] } {
  const lines = text.split('\n')
  const items: string[] = []
  while (lines.length && (lines[lines.length - 1].trim() === '' || lines[lines.length - 1].startsWith('>> '))) {
    const line = lines.pop()!
    if (line.startsWith('>> ') && line.slice(3).trim()) items.unshift(line.slice(3).trim())
  }
  return items.length ? { text: lines.join('\n').trimEnd(), items } : { text, items }
}

/** Every file the conversation made, newest last, each once. */
export function answerFiles(turns: Turn[]): Extract<Block, { type: 'file' | 'image' }>[] {
  const found: Extract<Block, { type: 'file' | 'image' }>[] = []
  for (const turn of turns)
    for (const block of turn.blocks)
      if ((block.type === 'file' || block.type === 'image') && !found.some((have) => have.path === block.path)) found.push(block)
  return found
}

/** Every card of the conversation, newest last. */
export const cardsOf = (turns: Turn[]) => turns.flatMap((turn) => turn.blocks.filter((block): block is Extract<Block, { type: 'card' }> => block.type === 'card'))
