// A stand-in for the Anthropic client at the SDK's boundary, for checks without a key: ALFA_ASSISTANT_STUB names a JSON script of rounds, each the
// content blocks the model would answer with. The stub turns them into the stream events the API sends (message_start, content_block_start, deltas,
// content_block_stop, message_delta, message_stop) and the final message, so the loop under test is the real one. It also writes every request it got to
// the script's `log` file, so a check can read what the loop sent (tools, system, cache markers).
import Anthropic from '@anthropic-ai/sdk'
import fs from 'node:fs'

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
