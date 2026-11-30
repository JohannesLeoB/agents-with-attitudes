// MCP servers the user connected in Settings > Connections: a web address (streamable HTTP) or a local command (stdio), with a token where needed.
// The official client connects, lists the server's tools, and the tools go to Claude as client tools of their own; a call runs through the client.
// The token is a key of the app (stored encrypted); for a local command it reaches the process as MCP_TOKEN.
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import type { Checked, McpServer } from '../shared/assistant_record'
import { readKey } from './assistant_keys'
import type { Schema } from './assistant_validate'
import type { Context, Outcome, Tool } from './assistant_tools'
import { changing } from './assistant_changes'
import { foreign } from './assistant_tools'
import * as settings from './settings'

const connected = new Map<string, { signature: string; client: Client }>()

/** The servers as the settings hold them. */
export function servers(): McpServer[] {
  const stored = settings.read(['assistant.mcp'])['assistant.mcp']
  return Array.isArray(stored) ? (stored as McpServer[]).filter((server) => server && typeof server.id === 'string') : []
}

async function open(server: McpServer): Promise<Client> {
  const token = await readKey(`mcp:${server.id}`)
  const signature = JSON.stringify([server, !!token])
  const have = connected.get(server.id)
  if (have?.signature === signature) return have.client
  await have?.client.close().catch(() => undefined)
  const client = new Client({ name: 'alfa_os', version: '0.1.0' })
  const transport = server.transport === 'stdio'
    ? new StdioClientTransport({ command: server.command, args: server.args ?? [], env: { ...(process.env as Record<string, string>), ...(token ? { MCP_TOKEN: token } : {}) } })
    : new StreamableHTTPClientTransport(new URL(server.url), { requestInit: { headers: token ? { authorization: `Bearer ${token}` } : {} } })
  await client.connect(transport)
  connected.set(server.id, { signature, client })
  return client
}

/** One real call: connect and list the tools. */
export async function check(server: McpServer): Promise<Checked> {
  try {
    const client = await open(server)
    const listed = await client.listTools()
    return { ok: true, detail: `${listed.tools.length}` }
  } catch (error) {
    connected.delete(server.id)
    return { ok: false, detail: String((error as Error).message ?? error) }
  }
}

const safe = (name: string) => name.toLowerCase().replace(/[^a-z0-9_]+/g, '_').replace(/^_+|_+$/g, '')

/** The tools of every connected server as client tools. A server that does not answer contributes none and does not stop the others. */
export async function tools(): Promise<Tool[]> {
  const found: Tool[] = []
  for (const server of servers()) {
    try {
      const client = await open(server)
      for (const remote of (await client.listTools()).tools) {
        const name = `${safe(server.name || server.id)}__${safe(remote.name)}`.slice(0, 64)
        const readOnly = remote.annotations?.readOnlyHint === true
        found.push({
          name,
          description: `[${server.name}] ${remote.description ?? remote.name}`,
          schema: (remote.inputSchema as Schema) ?? { type: 'object' },
          kind: readOnly ? 'read' : 'write',
          subject: (input) => `${remote.name}${input && Object.keys(input).length ? ' ' + JSON.stringify(input).slice(0, 80) : ''}`,
          async run(input: Record<string, unknown>, context: Context): Promise<Outcome> {
            const call = async () => {
              const answer = await client.callTool({ name: remote.name, arguments: input }, undefined, { signal: context.signal })
              const body = ((answer.content as { type: string; text?: string }[]) ?? []).map((part) => (part.type === 'text' ? part.text : `[${part.type}]`)).join('\n')
              return { body, error: answer.isError === true }
            }
            if (readOnly) {
              const made = await call()
              return { text: foreign(`mcp:${server.name}`, made.body), error: made.error, sources: [{ kind: 'web', label: server.name }] }
            }
            return changing(context, { tool: 'mcp_call', title: `${server.name}: ${remote.name}`, rows: Object.entries(input).map(([label, value]) => ({ label, value: typeof value === 'string' ? value : JSON.stringify(value) })) }, async () => {
              const made = await call()
              if (made.error) throw new Error(made.body)
              return { said: { key: 'assistant.done.mcp_call', args: [server.name, remote.name] }, text: foreign(`mcp:${server.name}`, made.body) }
            })
          },
        })
      }
    } catch {
      connected.delete(server.id)
    }
  }
  return found
}

export const closeAll = () => {
  for (const { client } of connected.values()) void client.close().catch(() => undefined)
  connected.clear()
}
