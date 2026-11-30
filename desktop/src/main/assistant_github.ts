// GitHub for the assistant, over the REST API with the user's token. Reads are free; what writes (an issue, a comment, a branch with one commit
// and its pull request) is called only after the user confirmed a card. A change of code never touches the default branch: it goes to a new branch
// as one commit and is opened as a pull request. `fetch` is the global one at call time, so a check can replace it.
import type { DiffFile, Block } from '../shared/assistant_record'

const api = 'https://api.github.com'

export class GitHubError extends Error {
  constructor(readonly status: number, message: string) {
    super(message)
  }
}

type Json = Record<string, any>

export async function call(token: string, method: string, route: string, body?: unknown): Promise<any> {
  const response = await fetch(route.startsWith('http') ? route : api + route, {
    method,
    headers: {
      accept: 'application/vnd.github+json',
      authorization: `Bearer ${token}`,
      'x-github-api-version': '2022-11-28',
      'user-agent': 'alfa_os',
      ...(body ? { 'content-type': 'application/json' } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  })
  const text = await response.text()
  let data: unknown
  try { data = text ? JSON.parse(text) : undefined } catch { data = text }
  if (!response.ok) throw new GitHubError(response.status, (data as Json | undefined)?.message ?? `HTTP ${response.status}`)
  return data
}

/** Whether a path stays inside the repository: no `..` or `.` segment, no empty one, no backslash or NUL, not absolute. */
export const insideRepository = (file: string) => !!file && !file.startsWith('/') && !/[\\\0]/.test(file) && file.split('/').every((part) => part !== '' && part !== '.' && part !== '..' && part.toLowerCase() !== '.git')

/** The words of a search without any qualifier that names another place: the repository of the call is the only one searched. */
export const plainQuery = (query: string) => query.replace(/(^|\s)-?(repo|org|user|owner|repository|path|in):\S*/gi, ' ').replace(/\s+/g, ' ').trim()

/** "owner/name", also from a full GitHub address. */
export function repoOf(value: string): string {
  const match = /^(?:https?:\/\/github\.com\/)?([\w.-]+\/[\w.-]+?)(?:\.git)?\/?$/.exec(value.trim())
  if (!match) throw new GitHubError(0, `not a repository: ${value}`)
  return match[1]
}

const user = (data: Json | null | undefined) => (data?.user?.login as string | undefined) ?? ''

export function issueBlock(repo: string, data: Json, id: string): Extract<Block, { type: 'issue' }> {
  return {
    type: 'issue', id, repo, number: data.number, title: data.title, state: data.state === 'closed' ? 'closed' : 'open', author: user(data),
    labels: (data.labels ?? []).map((label: Json | string) => (typeof label === 'string' ? label : label.name)), body: data.body ?? '', url: data.html_url, comments: data.comments,
  }
}

export async function listIssues(token: string, repo: string, options: { state?: string; labels?: string; query?: string; page?: number }): Promise<Json[]> {
  const state = options.state ?? 'open'
  if (options.query) {
    const q = `${plainQuery(options.query)} repo:${repo} is:issue${state === 'all' ? '' : ` is:${state}`}`
    const found = await call(token, 'GET', `/search/issues?q=${encodeURIComponent(q)}&per_page=30&page=${options.page ?? 1}`)
    return found.items
  }
  const labels = options.labels ? `&labels=${encodeURIComponent(options.labels)}` : ''
  const all = await call(token, 'GET', `/repos/${repo}/issues?state=${state}${labels}&per_page=30&page=${options.page ?? 1}`)
  return all.filter((entry: Json) => !entry.pull_request)
}

export async function readIssue(token: string, repo: string, number: number) {
  const issue = await call(token, 'GET', `/repos/${repo}/issues/${number}`)
  const comments = issue.comments ? await call(token, 'GET', `/repos/${repo}/issues/${number}/comments?per_page=100`) : []
  return { issue, comments: comments as Json[] }
}

export async function searchCode(token: string, repo: string, query: string): Promise<{ path: string; url: string; fragments: string[] }[]> {
  const found = await call(token, 'GET', `/search/code?q=${encodeURIComponent(`${plainQuery(query)} repo:${repo}`)}&per_page=30`)
  return found.items.map((item: Json) => ({ path: item.path, url: item.html_url, fragments: (item.text_matches ?? []).map((match: Json) => match.fragment) }))
}

/** A file's text at a ref (the default branch without one); a directory lists its entries. */
export async function readFile(token: string, repo: string, file: string, ref?: string): Promise<{ text?: string; entries?: string[]; sha: string; url: string }> {
  if (!insideRepository(file)) throw new GitHubError(0, `not a path inside the repository: ${file}`)
  const data = await call(token, 'GET', `/repos/${repo}/contents/${file.split('/').map(encodeURIComponent).join('/')}${ref ? `?ref=${encodeURIComponent(ref)}` : ''}`)
  if (Array.isArray(data)) return { entries: data.map((entry: Json) => entry.path + (entry.type === 'dir' ? '/' : '')), sha: '', url: '' }
  if (data.encoding === 'base64') return { text: Buffer.from(data.content, 'base64').toString('utf8'), sha: data.sha, url: data.html_url }
  // A large file comes without its content: the raw address has it.
  const raw = await fetch(data.download_url)
  return { text: await raw.text(), sha: data.sha, url: data.html_url }
}

export async function listCommits(token: string, repo: string, options: { path?: string; ref?: string; page?: number }): Promise<Json[]> {
  const query = [options.path && `path=${encodeURIComponent(options.path)}`, options.ref && `sha=${encodeURIComponent(options.ref)}`, `per_page=30`, `page=${options.page ?? 1}`].filter(Boolean).join('&')
  return call(token, 'GET', `/repos/${repo}/commits?${query}`)
}

export const createIssue = (token: string, repo: string, issue: { title: string; body: string; labels?: string[] }) => call(token, 'POST', `/repos/${repo}/issues`, issue)
export const createComment = (token: string, repo: string, number: number, body: string) => call(token, 'POST', `/repos/${repo}/issues/${number}/comments`, { body })

export type Edit = { path: string; content?: string; delete?: boolean }

/** The files as they are now against what the change makes of them, for the card. A file that is not there yet is created. */
export async function diffOf(token: string, repo: string, edits: Edit[], ref?: string): Promise<DiffFile[]> {
  return Promise.all(
    edits.map(async (edit) => {
      let before = ''
      let created = false
      try {
        before = (await readFile(token, repo, edit.path, ref)).text ?? ''
      } catch (error) {
        if (!(error instanceof GitHubError) || error.status !== 404) throw error
        created = true
      }
      return { path: edit.path, before, after: edit.delete ? '' : edit.content ?? '', created }
    }),
  )
}

const slug = (text: string) => text.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40) || 'change'

/** A new branch off the default branch with one commit of the edits, and a pull request from it. The default branch is only read. */
export async function openPullRequest(token: string, repo: string, change: { title: string; body: string; message: string; edits: Edit[] }) {
  const info = await call(token, 'GET', `/repos/${repo}`)
  const base: string = info.default_branch
  const head = await call(token, 'GET', `/repos/${repo}/git/ref/heads/${base}`)
  const parent = await call(token, 'GET', `/repos/${repo}/git/commits/${head.object.sha}`)
  const tree = await call(token, 'POST', `/repos/${repo}/git/trees`, {
    base_tree: parent.tree.sha,
    tree: change.edits.map((edit) => (edit.delete ? { path: edit.path, mode: '100644', type: 'blob', sha: null } : { path: edit.path, mode: '100644', type: 'blob', content: edit.content ?? '' })),
  })
  const commit = await call(token, 'POST', `/repos/${repo}/git/commits`, { message: change.message, tree: tree.sha, parents: [head.object.sha] })
  const branch = `assistant/${slug(change.title)}-${Date.now().toString(36)}`
  await call(token, 'POST', `/repos/${repo}/git/refs`, { ref: `refs/heads/${branch}`, sha: commit.sha })
  const pull = await call(token, 'POST', `/repos/${repo}/pulls`, { title: change.title, head: branch, base, body: change.body })
  return { pull, branch, base, commit: commit.sha as string }
}

export function pullBlock(repo: string, data: Json, branch: string, base: string, id: string, files: number, additions: number, deletions: number): Extract<Block, { type: 'pull' }> {
  return { type: 'pull', id, repo, number: data.number, title: data.title, branch, base, state: data.merged ? 'merged' : data.state === 'closed' ? 'closed' : 'open', url: data.html_url, files, additions, deletions }
}
