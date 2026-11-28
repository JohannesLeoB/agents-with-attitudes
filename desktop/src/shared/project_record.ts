// What the main process (and the browser's sample adapter) hand the Projects area: one folder, read the way FolderProjectAdapter.project reads it.
import type { Facts } from './project_facts'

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
  /** `unreadable` when the facts file exists but is not JSON the app can read: it is then never written over. */
  factsStatus: 'loaded' | 'unreadable'
  /** The browser's sample world keeps what only ClickUp and Clockodo know (tasks, times) here; the app leaves it out. */
  extras?: Record<string, unknown>
}

/** Which folder a record lives in. */
export type ProjectRef = { name: string; lead: boolean }

/** A file of a project folder, shaped like the area's stored files. `absolute` is where the app serves it from; the sample world has none. */
export type ProjectFileEntry = { id: string; name: string; size: number; type: string; folder: string; absolute?: string }

/** What a new folder starts from, as ProjectDraft.facts. */
export type ProjectDraft = { start: 'project' | 'lead' | 'supplement'; year: number; facts: Facts }

export type Failure = { error: { key: string; args: string[] } }
export type Result = { error?: { key: string; args: string[] } }
