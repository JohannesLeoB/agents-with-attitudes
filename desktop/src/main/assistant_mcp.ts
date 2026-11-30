// MCP servers the user connected in Settings > Connections: a web address (streamable HTTP) or a local command (stdio), with a token where needed.
// The official client connects once (when the app starts, when "Prüfen" is pressed or when a question first needs a server) and lists every page of the server's tools;
// the tools go to Claude as client tools of their own and a call runs through the client. A connection has a timeout and the user's Stop aborts it.
// A tool of a server counts as a change unless the user marked the server "nur lesend": a server's own hint decides nothing. A local command gets the SDK's safe
// environment and its own token, never the app's environment. What a server says (its descriptions and results) is foreign text.
import { createHash } from 'node:crypto'
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { getDefaultEnvironment, StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import type { Checked, McpServer } from '../shared/assistant_record'
import { changing } from './assistant_changes'
import { readKey } from './assistant_keys'
import { foreign, type Context, type Outcome, type Tool } from './assistant_tools'
import type { Schema } from './assistant_validate'
import * as settings from './settings'

const TIMEOUT = 20_000
const RETRY_AFTER = 60_000

type Held = { signature: string; client?: Client; tools: Tool[]; failedAt?: number }
const held = new Map<string, Held>()

/** The servers as the settings hold them. */
export function servers(): McpServer[] {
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
export async function tools(signal: AbortSignal): Promise<Tool[]> {
  const all = servers()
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
export async function check(server: McpServer): Promise<Checked> {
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

export const closeAll = () => {
  for (const { client } of held.values()) void client?.close().catch(() => undefined)
  held.clear()
}
