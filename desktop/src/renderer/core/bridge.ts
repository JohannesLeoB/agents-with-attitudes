// The one seam to the machine. In the app, the renderer reaches the user's data only through alfa://data and the preload bridge.
// In a plain browser (previews, checks) the same calls run on the sample world in acceptance/world, kept in the browser's store.
import { get, set } from 'idb-keyval'
import { useEffect } from 'react'
import type { Facts } from '../../shared/project_facts'
import type { FolderRules, ProjectDraft, ProjectFileEntry, ProjectRecord, ProjectRef, ProjectRename } from '../../shared/project_record'
import type { Failure, Result } from '../../shared/basics'
import type { MailAccount, MailBody, MailFolder, MailMessage, MailPage } from '../../shared/mail_record'
import type { KnowledgeSet } from '../../shared/knowledge_record'
import type { ConnectorReply, ConnectorState } from '../../shared/connector_record'
import type { PackFilter, StashContent, StashDataset, StashField, StashItem, StashPack, StashRow, StashStock, ValueOrigin } from '../../shared/stash_record'
import * as sampleAssistant from './sample/assistant'
import * as sampleEstimate from './sample/estimate'
import * as sampleKnowledge from './sample/knowledge'
import * as sampleMail from './sample/mail'
import * as sampleProjects from './sample/projects'
import * as sampleSettings from './sample/settings'
import * as sample from './sample/stash'
import type { ImportHints } from './stash_import'
import type { Note } from '../../shared/estimate/notes'
import type { Said, Checked, Conversation, ConversationSummary, Envelope, KeyKind, KeyState, McpServer, ModelEntry, NoticeKind, Send } from '../../shared/assistant_record'

/** The assistant's calls: in the app they go to the main process, which holds the keys and runs the turns; in a browser a recorded conversation answers. */
export type AssistantApi = {
  send: (input: Send) => Promise<{ conversation: string; turn: string }>
  stop: (conversation: string) => Promise<boolean>
  decide: (card: string, accept: boolean) => Promise<boolean>
  undo: (conversation: string, card: string) => Promise<{ said: Said; error?: boolean }>
  models: () => Promise<{ models: ModelEntry[]; error?: { kind: NoticeKind; text: string } }>
  keyState: () => Promise<KeyState>
  setKey: (kind: KeyKind, value: string) => Promise<Result>
  check: (kind: 'claude' | 'github' | 'mcp', server?: McpServer) => Promise<Checked>
  list: () => Promise<ConversationSummary[]>
  read: (id: string) => Promise<Conversation | undefined>
  change: (id: string, edit: { title?: string; pinned?: boolean }) => Promise<boolean>
  remove: (id: string) => Promise<boolean>
  issues: (repo: string) => Promise<{ number: number; title: string }[]>
  onEvent: (listener: (envelope: Envelope) => void) => () => void
  onAct: (listener: (request: { id: string; kind: string; args: unknown }) => Promise<unknown>) => () => void
}

declare global {
  interface Window {
    alfaShell?: {
      assistant: AssistantApi
      pdf: (name: string) => Promise<string>
      ready: () => void
      lock: {
        state: () => Promise<UnlockMeans>
        touch: (reason: string) => Promise<'granted' | 'refused' | 'cancelled' | 'unavailable'>
        setPasscode: (code: string, old?: string) => Promise<SettingsResult>
        check: (code: string) => Promise<{ ok: boolean; wait: number }>
      }
      shell: {
        report: (next: { areas?: { id: string; title: string }[]; locked?: boolean; unread?: number }) => Promise<void>
        notify: (title: string, body: string) => Promise<boolean>
        onCommand: (listener: (name: string, value?: string) => void) => () => void
      }
      saveWork: (name: string, text: string) => Promise<boolean>
      saveWorkSync: (name: string, text: string) => boolean
      pdfPage: (bytes: Uint8Array) => Promise<Uint8Array>
      saveDownload: (name: string, bytes: Uint8Array, ask: boolean) => Promise<string>
      pdfData: () => Promise<Uint8Array>
      saveZip: (name: string, entries: { name: string; bytes: Uint8Array }[]) => Promise<string>
      openFile: (path: string) => Promise<boolean>
      revealFile: (path: string) => Promise<boolean>
      previewFile: (path: string) => Promise<boolean>
      settingsWrite: (key: string, value: unknown) => Promise<SettingsResult>
      settingsSetPermission: (name: string, on: boolean) => Promise<SettingsResult>
      projectsWrite: (rules: FolderRules, ref: ProjectRef, old: Facts, next: Facts) => Promise<SettingsResult & { aside?: string }>
      projectsCreate: (rules: FolderRules, draft: ProjectDraft) => Promise<{ record: ProjectRecord } | Failure>
      projectsRename: (rules: FolderRules, ref: ProjectRef, change: ProjectRename) => Promise<{ record: ProjectRecord } | Failure>
      projectsAddFiles: (rules: FolderRules, ref: ProjectRef, folder: string, files: { name: string; bytes: Uint8Array }[]) => Promise<{ files: ProjectFileEntry[] } | Failure>
      projectsRemoveFile: (rules: FolderRules, ref: ProjectRef, id: string) => Promise<{ aside: string } | Failure>
      projectsRestoreFile: (rules: FolderRules, ref: ProjectRef, aside: string, id: string) => Promise<SettingsResult>
      projectsAddFolder: (rules: FolderRules, ref: ProjectRef, folder: string) => Promise<{ made: string } | Failure>
      projectsRemoveFolder: (rules: FolderRules, ref: ProjectRef, folder: string) => Promise<SettingsResult>
      projectsPromote: (rules: FolderRules, ref: ProjectRef, year: number) => Promise<{ record: ProjectRecord } | Failure>
      projectsDemote: (rules: FolderRules, ref: ProjectRef, leadName: string) => Promise<{ record: ProjectRecord } | Failure>
      projectsChooseFolder: () => Promise<SettingsResult & { path?: string }>
      estimate: (op: string, args?: unknown) => Promise<EstimateReply>
      connectorsStates: () => Promise<ConnectorState[] | Failure>
      connectorsSave: (id: string, values: Record<string, string>) => Promise<ConnectorState | Failure>
      connectorsCheck: (id: string) => Promise<ConnectorState | Failure>
      connectorsDisconnect: (id: string) => Promise<ConnectorState | Failure>
      connectorsTakeOver: (id: string) => Promise<ConnectorState | Failure>
      connectorsCall: (id: string, op: string, args: unknown[]) => Promise<ConnectorReply<unknown>>
      mailChange: (inlet: string, folder: string, id: string, next: MailChange) => Promise<SettingsResult & { id?: string; labels?: string[] }>
      mailSend: (inlet: string, mail: unknown, delay: number) => Promise<MailSent>
      mailUnsend: (token: string) => Promise<boolean>
      onMailSendDone: (listen: (done: MailDone) => void) => void
      stashRenameDataset: (dataset: string, name: string) => Promise<StashResult>
      stashSetPack: (dataset: string, pack: string) => Promise<StashResult>
      stashSetImageFile: (dataset: string, position: number, file: string) => Promise<StashResult>
      stashSetValue: (dataset: string, position: number, key: string, value: string | number | null, label?: string) => Promise<StashResult>
      stashSetQuantity: (dataset: string, position: number, target: number, who: string, text: string, reason: string) => Promise<StashResult>
      stashUndoStock: (dataset: string, position: number, who: string, undo: string, undoOf: string) => Promise<StashResult>
      stashAddItem: (dataset: string, name: string, preset: StashPreset) => Promise<StashResult & { position?: number }>
      stashDeleteItem: (dataset: string, position: number) => Promise<StashResult & { aside?: string }>
      stashRestoreItem: (dataset: string, asideFile: string) => Promise<StashResult & { position?: number; was?: number; unmoved?: string[] }>
      stashAddDataset: (id: string, pack: string, name: string) => Promise<StashResult & { dataset?: string }>
      stashChangeColumns: (dataset: string, fields: { id: string; name: string; type?: string }[]) => Promise<StashResult & { aside?: string }>
      stashRemoveDataset: (dataset: string) => Promise<StashResult & { aside?: string }>
      stashRestoreDataset: (aside: string) => Promise<StashResult & { dataset?: string }>
      stashSetImage: (dataset: string, position: number, picture: { name: string; bytes: Uint8Array } | undefined) => Promise<StashResult & { was?: string; now?: string }>
      stashImport: (dataset: string, fields: { id: string; name: string; type?: string }[], rows: StashRow[]) => Promise<StashResult & { positions?: number[] }>
    }
  }
}

/** A refusal from the Stash writes: a text key and its values, shown with t(). */
export type StashResult = Result & { kept?: { text: string; field: string } }
/** What the current filter hands a new item: its group, subgroup and place. */
export interface StashPreset { group?: string; subgroup?: string; place?: string }

export interface WorkEntry { name: string; modified: number }

const inApp = () => !!window.alfaShell

async function json<T>(path: string): Promise<T> {
  const response = await fetch('alfa://data' + path)
  if (!response.ok) throw new Error(await response.text())
  return response.json()
}

// The browser side: Draws works from acceptance/world/draws, changed copies in IndexedDB.
const sampleWorks = import.meta.glob('@world/draws/*.json', { eager: true, import: 'default' }) as Record<string, unknown>
const sampleName = (path: string) => decodeURIComponent(path.split('/').pop()!.replace(/\.json$/, ''))
type Kept = Record<string, { data: unknown; modified: number }>
async function keptWorks(): Promise<Kept> {
  const kept = (await get<Kept>('works')) ?? {}
  for (const [path, data] of Object.entries(sampleWorks)) kept[sampleName(path)] ??= { data, modified: 0 }
  return kept
}

export async function listWorks(): Promise<WorkEntry[]> {
  if (inApp()) return json<WorkEntry[]>('/works')
  return Object.entries(await keptWorks())
    .map(([name, work]) => ({ name, modified: work.modified }))
    .sort((a, b) => b.modified - a.modified || a.name.localeCompare(b.name))
}

export async function readWork(name: string): Promise<unknown> {
  if (inApp()) return json<unknown>('/work?name=' + encodeURIComponent(name))
  return structuredClone((await keptWorks())[name]?.data ?? [])
}

/** The first page of a PDF as a PNG; only the app can draw it. */
export async function pdfFirstPage(file: Blob): Promise<Blob> {
  if (!inApp()) throw new Error('pdf')
  const bytes = await window.alfaShell!.pdfPage(new Uint8Array(await file.arrayBuffer()))
  return new Blob([bytes as BlobPart], { type: 'image/png' })
}

/** Writes a work and waits for the disk: for the moment the window closes. Returns whether it is written; a browser has no closing to wait for. */
export function saveWorkNow(name: string, data: unknown): boolean {
  return inApp() ? window.alfaShell!.saveWorkSync(name, JSON.stringify(data)) : false
}

export async function saveWork(name: string, data: unknown) {
  if (inApp()) return void (await window.alfaShell!.saveWork(name, JSON.stringify(data)))
  const kept = await keptWorks()
  await set('works', { ...kept, [name]: { data, modified: Date.now() } })
}

/** The settings, keyed the way the Swift app keeps them in alfa.sqlite (values are the JSON it stores). In the app they are the Swift app's, in a browser the sample world. */
export type SettingsResult = Result
export const readSettings = (keys: string[]): Promise<Record<string, unknown>> =>
  inApp() ? json('/settings?keys=' + encodeURIComponent(keys.join(','))) : sampleSettings.read(keys)
/** The providers of the services the user connected (clickup, clockodo, google ...). A browser has the sample world's. */
export const readServices = (): Promise<string[]> => (inApp() ? json('/settings/services') : Promise.resolve(['clickup', 'clockodo']))

/** What the estimator answers: a value, or the sentence (a note of Resources/estimate.localizable.json) of why not. */
export type EstimateReply = { value: unknown } | { error: Note }
/** One call of the estimator (ops are those of src/shared/estimate/calls.ts). In the app the main process answers; in a browser the same code does, on a ledger in memory. */
export const estimateCall = <T>(op: string, args?: unknown): Promise<{ value: T } | { error: Note }> =>
  (inApp() ? window.alfaShell!.estimate(op, args) : sampleEstimate.call(op, args)) as Promise<{ value: T } | { error: Note }>

/** The service connections: their state, the entry of their credentials and their calls. A browser has none set up; its projects carry the sample world's tasks and times. */
const notSet = { error: { key: 'connector.fail.notSet', args: [] as string[] } }
export const connectorsStates = (): Promise<ConnectorState[] | Failure> => (inApp() ? window.alfaShell!.connectorsStates() : Promise.resolve([]))
export const connectorsSave = (id: string, values: Record<string, string>): Promise<ConnectorState | Failure> => (inApp() ? window.alfaShell!.connectorsSave(id, values) : Promise.resolve(notSet))
export const connectorsCheck = (id: string): Promise<ConnectorState | Failure> => (inApp() ? window.alfaShell!.connectorsCheck(id) : Promise.resolve(notSet))
export const connectorsDisconnect = (id: string): Promise<ConnectorState | Failure> => (inApp() ? window.alfaShell!.connectorsDisconnect(id) : Promise.resolve(notSet))
export const connectorsTakeOver = (id: string): Promise<ConnectorState | Failure> => (inApp() ? window.alfaShell!.connectorsTakeOver(id) : Promise.resolve(notSet))
/** One call of a service (the operations are those of src/main/connectors); the value is what the service answered. */
export async function connect<T>(id: string, op: string, ...args: unknown[]): Promise<{ value: T } | Failure> {
  return inApp() ? ((await window.alfaShell!.connectorsCall(id, op, args)) as { value: T } | Failure) : notSet
}
/** Whether the app talks to the services itself; a browser shows the sample world. */
export const connectable = () => inApp()

/** What each permission shares; `missing` names a table or column of the Swift database that is not there, the rest are the defaults. */
export const readPermissions = (): Promise<{ values: Record<string, boolean>; missing?: string }> =>
  inApp() ? json('/settings/permissions') : sampleSettings.permissions()
export const writeSetting = (key: string, value: unknown): Promise<SettingsResult> =>
  inApp() ? window.alfaShell!.settingsWrite(key, value) : sampleSettings.write(key, value)
export const setPermission = (name: string, on: boolean): Promise<SettingsResult> =>
  inApp() ? window.alfaShell!.settingsSetPermission(name, on) : sampleSettings.setPermission(name, on)

/** The projects. In the app they are the Swift app's folders (the one in Swift's bookmark, else the one chosen in this app), read through alfa://data and written through the main process; in a browser the sample world.
 * Tasks, milestones and times come from ClickUp and Clockodo over the network: the app leaves them out. */
export type { Facts, FolderRules, ProjectDraft, ProjectFileEntry, ProjectRecord, ProjectRef, ProjectRename }
export const projectsList = (rules: FolderRules): Promise<{ projects: ProjectRecord[]; problem?: { key: string; args: string[] } }> =>
  inApp() ? json('/projects?rules=' + encodeURIComponent(JSON.stringify(rules))) : sampleProjects.list(rules)
/** The project folder the app resolved: from Swift's bookmark or the path chosen in this app; `none` when neither gives one. A browser has none. */
export const projectsRoot = (): Promise<{ path?: string; source: 'bookmark' | 'setting' | 'none' }> =>
  inApp() ? json('/projects/root') : Promise.resolve({ source: 'none' })
export const projectsFiles = (rules: FolderRules, ref: ProjectRef): Promise<{ files: ProjectFileEntry[] } | Failure> =>
  inApp() ? json(`/projects/files?rules=${encodeURIComponent(JSON.stringify(rules))}&ref=${encodeURIComponent(JSON.stringify(ref))}`) : sampleProjects.files(ref)
/** Writes the change from `old` to `next` into the project's facts file, keeping whatever else the file holds. */
export const projectsWrite = (rules: FolderRules, ref: ProjectRef, old: Facts, next: Facts): Promise<SettingsResult & { aside?: string }> =>
  inApp() ? window.alfaShell!.projectsWrite(rules, ref, old, next) : sampleProjects.write(ref, old, next)
export const projectsCreate = (rules: FolderRules, draft: ProjectDraft): Promise<{ record: ProjectRecord } | Failure> =>
  inApp() ? window.alfaShell!.projectsCreate(rules, draft) : sampleProjects.create(rules, draft)
/** Renames the project's folder on disk, by name or by number. */
export const projectsRename = (rules: FolderRules, ref: ProjectRef, change: ProjectRename): Promise<{ record: ProjectRecord } | Failure> =>
  inApp() ? window.alfaShell!.projectsRename(rules, ref, change) : sampleProjects.rename(rules, ref, change)
/** Opens the folder dialog and keeps the chosen folder as the projects folder; nothing is chosen in a browser. */
export const projectsChooseFolder = (): Promise<SettingsResult & { path?: string }> =>
  inApp() ? window.alfaShell!.projectsChooseFolder() : Promise.resolve({})
// What only the sample world has: the data of the networked services (tasks, milestones, times). The app refuses them until it has those connections.
export const projectsKeep = (ref: ProjectRef, extras: Record<string, unknown>): Promise<SettingsResult> =>
  inApp() ? Promise.resolve({}) : sampleProjects.keep(ref, extras)
/** Copies files into a folder of the project ("" is the project folder). */
export async function projectsAddFiles(rules: FolderRules, ref: ProjectRef, folder: string, files: File[]): Promise<{ files: ProjectFileEntry[] } | Failure> {
  if (!inApp()) return sampleProjects.addFiles(ref, folder, files)
  const bytes = await Promise.all(files.map(async (file) => ({ name: file.name, bytes: new Uint8Array(await file.arrayBuffer()) })))
  return window.alfaShell!.projectsAddFiles(rules, ref, folder, bytes)
}
/** Moves a file of the project aside; `aside` brings it back. */
export const projectsRemoveFile = (rules: FolderRules, ref: ProjectRef, id: string): Promise<{ aside: string } | Failure> =>
  inApp() ? window.alfaShell!.projectsRemoveFile(rules, ref, id) : sampleProjects.removeFile(ref, id)
export const projectsRestoreFile = (rules: FolderRules, ref: ProjectRef, aside: string, id: string): Promise<SettingsResult> =>
  inApp() ? window.alfaShell!.projectsRestoreFile(rules, ref, aside, id) : sampleProjects.restoreFile(ref, aside, id)
export const projectsAddFolder = (rules: FolderRules, ref: ProjectRef, folder: string): Promise<{ made: string } | Failure> =>
  inApp() ? window.alfaShell!.projectsAddFolder(rules, ref, folder) : sampleProjects.addFolder(ref, folder)
export const projectsRemoveFolder = (rules: FolderRules, ref: ProjectRef, folder: string): Promise<SettingsResult> =>
  inApp() ? window.alfaShell!.projectsRemoveFolder(rules, ref, folder) : sampleProjects.removeFolder(ref, folder)
/** Turns a lead into a numbered project, and back. */
export const projectsPromote = (rules: FolderRules, ref: ProjectRef, year: number): Promise<{ record: ProjectRecord } | Failure> =>
  inApp() ? window.alfaShell!.projectsPromote(rules, ref, year) : sampleProjects.promote(rules, ref, year)
export const projectsDemote = (rules: FolderRules, ref: ProjectRef, leadName: string): Promise<{ record: ProjectRecord } | Failure> =>
  inApp() ? window.alfaShell!.projectsDemote(rules, ref, leadName) : sampleProjects.demote(rules, ref, leadName)
/** The bytes of a project file: in the app read from its folder, in a browser from the copy the app kept. */
export async function projectFileBlob(file: ProjectFileEntry): Promise<Blob | undefined> {
  if (!file.absolute) return sampleProjects.blob(file)
  const response = await fetch(fileURL(file.absolute))
  return response.ok ? response.blob() : undefined
}

/** The Stash. In the app it is the Swift app's, read through alfa://data and written through the main process; in a browser it is the sample world. */
/** In the app a rename and a change of columns are two writes; the columns' result is the one that can be undone. */
async function changeInApp(dataset: string, change: { name?: string; fields?: StashField[] }): Promise<StashResult & { aside?: string }> {
  const renamed = change.name !== undefined ? await window.alfaShell!.stashRenameDataset(dataset, change.name) : {}
  if (renamed.error || !change.fields) return renamed
  return window.alfaShell!.stashChangeColumns(dataset, change.fields.map(({ id, name, type }) => ({ id, name, type })))
}

/** The pack an area starts from; none with ''. */
export const stashSetPack = (dataset: string, pack: string): Promise<StashResult> =>
  inApp() ? window.alfaShell!.stashSetPack(dataset, pack) : sample.setPack(dataset, pack)
export const stashSetImageFile = (dataset: string, position: number, file: string): Promise<StashResult> =>
  inApp() ? window.alfaShell!.stashSetImageFile(dataset, position, file) : Promise.resolve({})
export const stashDatasets = (): Promise<StashDataset[]> => (inApp() ? json('/stash/datasets') : sample.datasets())
export const stashItems = (dataset: string): Promise<StashContent> =>
  inApp() ? json('/stash/items?dataset=' + encodeURIComponent(dataset)) : sample.items(dataset)
export const stashPacks = (): Promise<StashPack[]> => (inApp() ? json('/stash/packs') : sample.packs())
export const stashHints = async (): Promise<ImportHints> => (inApp() ? { aliases: {}, price: [] } : sample.importHints())

/** Text typed into a number field is not a number: the result's `kept` names the extra field "<label> (Originaltext)" that holds it. */
export const stashSetValue = (dataset: string, position: number, key: string, value: string | number | null, label?: string): Promise<StashResult> =>
  inApp() ? window.alfaShell!.stashSetValue(dataset, position, key, value, label) : sample.setValue(dataset, position, key, value, label)
export const stashSetQuantity = (dataset: string, position: number, target: number, who: string, text: string, reason: string): Promise<StashResult> =>
  inApp() ? window.alfaShell!.stashSetQuantity(dataset, position, target, who, text, reason) : sample.setQuantity(dataset, position, target, who, text, reason)
export const stashUndoStock = (dataset: string, position: number, who: string, undo: string, undoOf: string): Promise<StashResult> =>
  inApp() ? window.alfaShell!.stashUndoStock(dataset, position, who, undo, undoOf) : sample.undoStock(dataset, position, who, undo, undoOf)
export const stashAddItem = (dataset: string, name: string, preset: StashPreset): Promise<StashResult & { position?: number }> =>
  inApp() ? window.alfaShell!.stashAddItem(dataset, name, preset) : sample.addItem(dataset, name, preset)
export const stashDeleteItem = (dataset: string, position: number): Promise<StashResult & { aside?: string }> =>
  inApp() ? window.alfaShell!.stashDeleteItem(dataset, position) : sample.deleteItem(dataset, position)
export const stashRestoreItem = (dataset: string, asideFile: string): Promise<StashResult & { position?: number; was?: number; unmoved?: string[] }> =>
  inApp() ? window.alfaShell!.stashRestoreItem(dataset, asideFile) : sample.restoreItem(dataset, asideFile)

/** The area gets the id the caller names. */
export const stashAddDataset = (id: string, pack: string, name: string): Promise<StashResult & { dataset?: string }> =>
  inApp() ? window.alfaShell!.stashAddDataset(id, pack, name) : sample.addDataset(id, pack, name)
/** Renames an area or changes its columns; in the app only the rename is there. The result's aside takes it back with stashRestoreDataset. */
export const stashChangeDataset = (dataset: string, change: { name?: string; fields?: StashField[] }): Promise<StashResult & { aside?: string }> =>
  inApp() ? changeInApp(dataset, change) : sample.changeDataset(dataset, change)
/** Every row becomes its own item; the result's positions are the items made, which an undo deletes again. */
export const stashImport = (dataset: string, fields: StashField[], rows: StashRow[]): Promise<StashResult & { positions?: number[] }> =>
  inApp() ? window.alfaShell!.stashImport(dataset, fields, rows) : sample.importRows(dataset, fields, rows)
export const stashRemoveDataset = (dataset: string): Promise<StashResult & { aside?: string }> =>
  inApp() ? window.alfaShell!.stashRemoveDataset(dataset) : sample.removeDataset(dataset)
export const stashRestoreDataset = (aside: string): Promise<StashResult & { dataset?: string }> =>
  inApp() ? window.alfaShell!.stashRestoreDataset(aside) : sample.restoreDataset(aside)
/** The result names the picture file before and after, so that a change of picture can be taken back with stashSetImageFile. */
export const stashSetImage = async (dataset: string, position: number, file: File | undefined): Promise<StashResult & { was?: string; now?: string }> =>
  inApp()
    ? window.alfaShell!.stashSetImage(dataset, position, file && { name: file.name, bytes: new Uint8Array(await file.arrayBuffer()) })
    : sample.setImage(dataset, position, file)

/** The mail. In the app it is the Swift app's cache in alfa.sqlite, read through alfa://data; changes go to the server over IMAP or Gmail and into the cache.
 * In a browser it is the sample world, which takes writes. */
export type { PackFilter, StashContent, StashDataset, StashField, StashItem, StashPack, StashRow, StashStock, ValueOrigin }
export type { MailAccount, MailBody, MailFolder, MailMessage, MailPage }
export const mailAccounts = (): Promise<{ accounts: MailAccount[]; now: string; missing?: string }> =>
  inApp() ? json('/mail/accounts') : sampleMail.accounts()
export const mailFolders = (inlet: string): Promise<MailFolder[]> =>
  inApp() ? json('/mail/folders?inlet=' + encodeURIComponent(inlet)) : sampleMail.folders(inlet)
export const mailMessages = (inlet: string, folder: string, offset: number, limit: number): Promise<MailPage> =>
  inApp() ? json(`/mail/messages?inlet=${encodeURIComponent(inlet)}&folder=${encodeURIComponent(folder)}&offset=${offset}&limit=${limit}`) : sampleMail.messages(inlet, folder, offset, limit)
export const mailBody = (inlet: string, id: string): Promise<MailBody> =>
  inApp() ? json(`/mail/body?inlet=${encodeURIComponent(inlet)}&id=${encodeURIComponent(id)}`) : sampleMail.body(inlet, id)
/** What a change to a mail can be: read or unread, flagged, moved to another folder, deleted for good. */
export type MailChange = { seen?: boolean; flagged?: boolean; folder?: string; deleted?: boolean; restoreLabels?: string[] }
/** What a send answers: where the copy lies, the token of a held mail, or the reason only the copy could not be filed (the mail itself went out). */
export type MailSent = SettingsResult & { sent?: { folder: string; id: string }; held?: string; copyFailed?: Failure['error'] }
/** How a held mail's send ended: the send failed, or only the copy in the sent folder. */
export type MailDone = { failure: Failure['error'] | null; copyFailure: Failure['error'] | null }
/** Marks a message read or flagged, moves it, or deletes it. In the app the server changes first; the result's id is the message's id after a move. */
export const mailChange = (inlet: string, folder: string, id: string, next: MailChange): Promise<SettingsResult & { id?: string; labels?: string[] }> =>
  inApp() ? window.alfaShell!.mailChange(inlet, folder, id, next) : sampleMail.change(inlet, folder, id, next)
export type MailOut = { from: string; to: string; cc?: string; bcc?: string; subject: string; text: string; html?: string; attachments: MailMessage['attachments'] }
/** Sends a mail. In the app it goes out after `delay` seconds (held: the result's `held` takes it back) or at once (`sent` names the copy in the sent folder); the sample world files it under sent. */
export async function mailSend(inlet: string, mail: MailOut, delay = 0): Promise<MailSent> {
  if (!inApp()) return sampleMail.send(inlet, mail)
  const attachments = await Promise.all(mail.attachments.map(async (a) => {
    const blob = await get<Blob>(`file:${a.id}`)
    return { filename: a.filename, mimeType: a.mimeType, bytes: new Uint8Array(blob ? await blob.arrayBuffer() : new ArrayBuffer(0)) }
  }))
  return window.alfaShell!.mailSend(inlet, { ...mail, attachments }, delay)
}
/** Takes back a held mail (`id` is the token `mailSend` gave), or removes the filed copy in the sample world. */
export const mailUnsend = async (inlet: string, folder: string, id: string): Promise<SettingsResult> =>
  inApp() ? ((await window.alfaShell!.mailUnsend(id)) ? {} : { error: { key: 'mail.app.alreadySent', args: [] } }) : sampleMail.unsend(inlet, folder, id)
/** Tells the page when a held mail went out or failed (null: it went out). */
export const onMailSendDone = (listen: (done: MailDone) => void) => window.alfaShell?.onMailSendDone(listen)

/** The assistant. */
export const assistantApi = (): AssistantApi => (inApp() ? window.alfaShell!.assistant : sampleAssistant.api)

/** The knowledge sets: every pack folder with atoms in it in the app, the sample copy of the knowledge branch in a browser. */
export type { KnowledgeSet }
export const knowledgeRead = (): Promise<KnowledgeSet[]> => (inApp() ? json('/knowledge') : sampleKnowledge.read())

/** The URL of a file on disk; with `thumb` a copy at most that wide, for lists. */
export const fileURL = (path: string, thumb?: number) => 'alfa://data/file?path=' + encodeURIComponent(path) + (thumb ? '&thumb=' + thumb : '')

/** Saves the page's print form as a PDF where the user chooses; returns the path, or '' when cancelled. A browser prints instead. */
export async function savePDF(name: string): Promise<string> {
  if (inApp()) return window.alfaShell!.pdf(name)
  window.print()
  return ''
}

/** The page's print form as PDF bytes; a browser cannot give them. */
export async function pdfBytes(): Promise<Blob | undefined> {
  return inApp() ? new Blob([new Uint8Array(await window.alfaShell!.pdfData())], { type: 'application/pdf' }) : undefined
}

export const signalReady = () => window.alfaShell?.ready()

/** An area says its first data is on screen: a snapshot (ALFA_SNAPSHOT) is taken then. Without `ready` it waits. */
export function useSignalReady(ready = true) {
  useEffect(() => {
    if (ready) setTimeout(signalReady, 0)
  }, [ready])
}

/** The Mac opens the file in its program, shows it in Finder, or previews it with Quick Look. A browser has no disk path: nothing happens. */
export const openFile = (path: string): Promise<boolean> => (inApp() ? window.alfaShell!.openFile(path) : Promise.resolve(false))
export const revealFile = (path: string): Promise<boolean> => (inApp() ? window.alfaShell!.revealFile(path) : Promise.resolve(false))
export const previewFile = (path: string): Promise<boolean> => (inApp() ? window.alfaShell!.previewFile(path) : Promise.resolve(false))

/** Packs files into one zip in Downloads (the app only). Returns the path. */
export async function saveZip(name: string, files: { name: string; blob: Blob }[]): Promise<string> {
  if (!inApp()) throw new Error('zip')
  const entries = await Promise.all(files.map(async (file) => ({ name: file.name, bytes: new Uint8Array(await file.blob.arrayBuffer()) })))
  return window.alfaShell!.saveZip(name, entries)
}

/** Writes a file into Downloads (a number is added when the name is taken); with `ask` the save dialog opens first, starting in Downloads with the full name. Returns the path, or '' when cancelled. In a browser it downloads instead. */
export async function saveDownload(name: string, blob: Blob, ask = false): Promise<string> {
  if (inApp()) return window.alfaShell!.saveDownload(name, new Uint8Array(await blob.arrayBuffer()), ask)
  const link = Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: name })
  link.click()
  window.setTimeout(() => URL.revokeObjectURL(link.href), 1000)
  return name
}

/** The lock's means: what the Mac can unlock with, Touch ID, and the passcode the user set. A browser has none, so nothing locks there. */
export type UnlockMeans = { touchID: boolean; passcode: boolean; /** The main process holds the app locked: it was locked at the start, or the page asked and it agreed. */ locked: boolean }
export const lockState = (): Promise<UnlockMeans> => (inApp() ? window.alfaShell!.lock.state() : Promise.resolve({ touchID: false, passcode: false, locked: false }))
export const lockTouch = (reason: string) => (inApp() ? window.alfaShell!.lock.touch(reason) : Promise.resolve('unavailable' as const))
/** Sets the passcode (an empty one removes it); when there is one, the old one has to be given. */
export const lockSetPasscode = (code: string, old?: string): Promise<SettingsResult> => (inApp() ? window.alfaShell!.lock.setPasscode(code, old) : Promise.resolve({}))
/** One try of the passcode: `ok` opens the app (in the main process), else `wait` is the seconds before the next try is taken. */
export const lockCheck = (code: string): Promise<{ ok: boolean; wait: number }> => (inApp() ? window.alfaShell!.lock.check(code) : Promise.resolve({ ok: false, wait: 0 }))

/** What the window tells the Mac: the areas for the menu bar, the lock, the unread mails for the Dock icon. */
export const tellShell = (next: { areas?: { id: string; title: string }[]; locked?: boolean; unread?: number }) => void window.alfaShell?.shell.report(next)
/** A system notification while the window is in the background; false when none was shown. */
export const notifyShell = (title: string, body: string) => (inApp() ? window.alfaShell!.shell.notify(title, body) : Promise.resolve(false))
/** The commands the menu bar sends; the way to stop listening. */
export const onShellCommand = (listen: (name: string, value?: string) => void) => window.alfaShell?.shell.onCommand(listen)
