// What the main process (and the browser's sample adapter) hand the Projects area: one folder, read the way FolderProjectAdapter.project reads it.
import type { Facts } from './project_facts'

// The one shape of a refusal the person reads: a key of Resources/*.localizable.json and its values, shown with t().
export type Failure = { error: { key: string; args: string[] } }
export type Result = { error?: Failure['error'] }

export type SchemeFolder = { name: string; children: SchemeFolder[] }

/** The part of FolderScheme the project folders need; the area passes what it read from the settings. */
export type FolderRules = { rootPattern: string; factsFile: string; leadFolder: string; folders: SchemeFolder[] }

export type ProjectRecord = {
  /** Year-serial for a numbered folder, else the folder name; a lead is `<leadFolder>/<name>`. */
  id: string
  /** The folder's name. */
  name: string
  lead: boolean
  year?: number
  serial?: number
  /** From the folder name, else from the facts. */
  customer: string
  code: string
  modified?: number
  facts: Facts
  /** `unreadable` when the facts file's content is no JSON object: a change sets it aside next to itself and writes a new one. A file that cannot be read at all is left alone; a change to it fails. */
  factsStatus: 'loaded' | 'unreadable'
  /** The browser's sample world keeps what only ClickUp and Clockodo know (tasks, times) here; the app leaves it out. */
  extras?: Record<string, unknown>
}

/** Which folder a record lives in. */
export type ProjectRef = { name: string; lead: boolean }

/** A file or folder of a project folder, shaped like the area's stored files. `folder` is the path of the folder it lies in, below the project folder (empty at the top).
 * `directory` marks a folder row, also an empty one. `absolute` is where the app serves it from; the sample world has none. */
export type ProjectFileEntry = { id: string; name: string; size: number; type: string; folder: string; absolute?: string; directory?: boolean }

/** What a rename changes: the folder name, or the number (year-serial) inside it. */
export type ProjectRename = { name?: string; number?: string }

/** What a new folder starts from, as ProjectDraft.facts. */
export type ProjectDraft = { start: 'project' | 'lead' | 'supplement'; year: number; facts: Facts }
