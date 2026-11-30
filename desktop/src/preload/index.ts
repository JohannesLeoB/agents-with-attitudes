import { contextBridge, ipcRenderer } from 'electron'
import type { Result } from '../shared/basics'

contextBridge.exposeInMainWorld('alfaShell', {
  pdf: (name: string): Promise<string> => ipcRenderer.invoke('pdf', name),
  ready: () => ipcRenderer.send('ready'),
  lock: {
    state: (): Promise<{ touchID: boolean; passcode: boolean; locked: boolean }> => ipcRenderer.invoke('lockState'),
    touch: (reason: string): Promise<'granted' | 'refused' | 'cancelled' | 'unavailable'> => ipcRenderer.invoke('lockTouch', reason),
    setPasscode: (code: string, old?: string): Promise<Result> => ipcRenderer.invoke('lockSetPasscode', code, old),
    check: (code: string): Promise<{ ok: boolean; wait: number }> => ipcRenderer.invoke('lockCheck', code),
  },
  shell: {
    report: (next: { areas?: { id: string; title: string }[]; locked?: boolean; unread?: number }): Promise<void> => ipcRenderer.invoke('shellReport', next),
    notify: (title: string, body: string): Promise<boolean> => ipcRenderer.invoke('shellNotify', title, body),
    /** The commands of the menu bar; returns the way to stop listening. */
    onCommand: (listener: (name: string, value?: string) => void): (() => void) => {
      const wrapped = (_event: unknown, name: string, value?: string) => listener(name, value)
      ipcRenderer.on('shell:command', wrapped)
      return () => void ipcRenderer.removeListener('shell:command', wrapped)
    },
  },
  saveWork: (name: string, text: string): Promise<boolean> => ipcRenderer.invoke('saveWork', name, text),
  pdfPage: (bytes: Uint8Array): Promise<Uint8Array> => ipcRenderer.invoke('pdfPage', bytes),
  saveWorkSync: (name: string, text: string): boolean => ipcRenderer.sendSync('saveWorkSync', name, text),
  stashSetValue: (dataset: string, position: number, key: string, value: string | number | null, label?: string): Promise<Result & { kept?: { text: string; field: string } }> =>
    ipcRenderer.invoke('stashSetValue', dataset, position, key, value, label),
  stashSetQuantity: (dataset: string, position: number, target: number, who: string, text: string, reason: string): Promise<Result> =>
    ipcRenderer.invoke('stashSetQuantity', dataset, position, target, who, text, reason),
  stashUndoStock: (dataset: string, position: number, who: string, undo: string, undoOf: string): Promise<Result> =>
    ipcRenderer.invoke('stashUndoStock', dataset, position, who, undo, undoOf),
  stashAddItem: (dataset: string, name: string, preset: { group?: string; subgroup?: string; place?: string }): Promise<Result & { position?: number }> =>
    ipcRenderer.invoke('stashAddItem', dataset, name, preset),
  stashDeleteItem: (dataset: string, position: number): Promise<Result & { aside?: string }> =>
    ipcRenderer.invoke('stashDeleteItem', dataset, position),
  stashRestoreItem: (dataset: string, asideFile: string): Promise<Result & { position?: number; was?: number; unmoved?: string[] }> =>
    ipcRenderer.invoke('stashRestoreItem', dataset, asideFile),
  stashAddDataset: (id: string, pack: string, name: string): Promise<Result & { dataset?: string }> =>
    ipcRenderer.invoke('stashAddDataset', id, pack, name),
  stashChangeColumns: (dataset: string, fields: { id: string; name: string; type?: string }[]): Promise<Result & { aside?: string }> =>
    ipcRenderer.invoke('stashChangeColumns', dataset, fields),
  stashRemoveDataset: (dataset: string): Promise<Result & { aside?: string }> => ipcRenderer.invoke('stashRemoveDataset', dataset),
  stashRestoreDataset: (aside: string): Promise<Result & { dataset?: string }> => ipcRenderer.invoke('stashRestoreDataset', aside),
  stashSetImage: (dataset: string, position: number, picture: { name: string; bytes: Uint8Array } | undefined): Promise<Result & { was?: string; now?: string }> =>
    ipcRenderer.invoke('stashSetImage', dataset, position, picture),
  stashImport: (dataset: string, fields: { id: string; name: string; type?: string }[], rows: { id: string; values: Record<string, string | number>; origin: string }[]): Promise<Result & { positions?: number[] }> =>
    ipcRenderer.invoke('stashImport', dataset, fields, rows),
  stashRenameDataset: (dataset: string, name: string): Promise<Result> =>
    ipcRenderer.invoke('stashRenameDataset', dataset, name),
  stashSetImageFile: (dataset: string, position: number, file: string): Promise<Result> => ipcRenderer.invoke('stashSetImageFile', dataset, position, file),
  stashSetPack: (dataset: string, pack: string): Promise<Result> => ipcRenderer.invoke('stashSetPack', dataset, pack),
  settingsWrite: (key: string, value: unknown): Promise<Result> =>
    ipcRenderer.invoke('settingsWrite', key, value),
  settingsSetPermission: (name: string, on: boolean): Promise<Result> =>
    ipcRenderer.invoke('settingsSetPermission', name, on),
  projectsWrite: (rules: unknown, ref: unknown, old: unknown, next: unknown): Promise<Result> =>
    ipcRenderer.invoke('projectsWrite', rules, ref, old, next),
  projectsCreate: (rules: unknown, draft: unknown): Promise<unknown> => ipcRenderer.invoke('projectsCreate', rules, draft),
  projectsRename: (rules: unknown, ref: unknown, change: unknown): Promise<unknown> => ipcRenderer.invoke('projectsRename', rules, ref, change),
  projectsAddFiles: (rules: unknown, ref: unknown, folder: string, files: unknown): Promise<unknown> => ipcRenderer.invoke('projectsAddFiles', rules, ref, folder, files),
  projectsRemoveFile: (rules: unknown, ref: unknown, id: string): Promise<unknown> => ipcRenderer.invoke('projectsRemoveFile', rules, ref, id),
  projectsRestoreFile: (rules: unknown, ref: unknown, aside: string, id: string): Promise<unknown> => ipcRenderer.invoke('projectsRestoreFile', rules, ref, aside, id),
  projectsAddFolder: (rules: unknown, ref: unknown, folder: string): Promise<unknown> => ipcRenderer.invoke('projectsAddFolder', rules, ref, folder),
  projectsRemoveFolder: (rules: unknown, ref: unknown, folder: string): Promise<unknown> => ipcRenderer.invoke('projectsRemoveFolder', rules, ref, folder),
  projectsPromote: (rules: unknown, ref: unknown, year: number): Promise<unknown> => ipcRenderer.invoke('projectsPromote', rules, ref, year),
  projectsDemote: (rules: unknown, ref: unknown, leadName: string): Promise<unknown> => ipcRenderer.invoke('projectsDemote', rules, ref, leadName),
  projectsChooseFolder: (): Promise<unknown> => ipcRenderer.invoke('projectsChooseFolder'),
  estimate: (op: string, args?: unknown): Promise<unknown> => ipcRenderer.invoke('estimate', op, args),
  connectorsStates: (): Promise<unknown> => ipcRenderer.invoke('connectorsStates'),
  connectorsSave: (id: string, values: Record<string, string>): Promise<unknown> => ipcRenderer.invoke('connectorsSave', id, values),
  connectorsCheck: (id: string): Promise<unknown> => ipcRenderer.invoke('connectorsCheck', id),
  connectorsDisconnect: (id: string): Promise<unknown> => ipcRenderer.invoke('connectorsDisconnect', id),
  connectorsTakeOver: (id: string): Promise<unknown> => ipcRenderer.invoke('connectorsTakeOver', id),
  connectorsCall: (id: string, op: string, args: unknown[]): Promise<unknown> => ipcRenderer.invoke('connectorsCall', id, op, args),
  mailChange: (inlet: string, folder: string, id: string, next: unknown): Promise<unknown> => ipcRenderer.invoke('mailChange', inlet, folder, id, next),
  mailSend: (inlet: string, mail: unknown, delay: number): Promise<unknown> => ipcRenderer.invoke('mailSend', inlet, mail, delay),
  mailUnsend: (token: string): Promise<boolean> => ipcRenderer.invoke('mailUnsend', token),
  onMailSendDone: (listen: (done: { failure: { key: string; args: string[] } | null; copyFailure: { key: string; args: string[] } | null }) => void) => {
    ipcRenderer.on('mailSendDone', (_event, done) => listen(done))
  },
  openFile: (file: string): Promise<boolean> => ipcRenderer.invoke('openFile', file),
  revealFile: (file: string): Promise<boolean> => ipcRenderer.invoke('revealFile', file),
  previewFile: (file: string): Promise<boolean> => ipcRenderer.invoke('previewFile', file),
  saveZip: (name: string, entries: { name: string; bytes: Uint8Array }[]): Promise<string> => ipcRenderer.invoke('saveZip', name, entries),
  pdfData: (): Promise<Uint8Array> => ipcRenderer.invoke('pdfData'),
  saveDownload: (name: string, bytes: Uint8Array, ask: boolean): Promise<string> => ipcRenderer.invoke('saveDownload', name, bytes, ask),
  assistant: {
    send: (input: unknown): Promise<{ conversation: string; turn: string }> => ipcRenderer.invoke('assistantSend', input),
    stop: (conversation: string): Promise<boolean> => ipcRenderer.invoke('assistantStop', conversation),
    decide: (card: string, accept: boolean): Promise<boolean> => ipcRenderer.invoke('assistantDecide', card, accept),
    undo: (conversation: string, card: string): Promise<{ text: string; error?: boolean }> => ipcRenderer.invoke('assistantUndo', conversation, card),
    models: (): Promise<unknown> => ipcRenderer.invoke('assistantModels'),
    keyState: (): Promise<unknown> => ipcRenderer.invoke('assistantKeyState'),
    setKey: (kind: string, value: string): Promise<unknown> => ipcRenderer.invoke('assistantSetKey', kind, value),
    check: (kind: string, server?: unknown): Promise<unknown> => ipcRenderer.invoke('assistantCheck', kind, server),
    list: (): Promise<unknown> => ipcRenderer.invoke('assistantList'),
    issues: (repo: string): Promise<unknown> => ipcRenderer.invoke('assistantIssues', repo),
    read: (id: string): Promise<unknown> => ipcRenderer.invoke('assistantRead', id),
    change: (id: string, edit: unknown): Promise<boolean> => ipcRenderer.invoke('assistantChange', id, edit),
    remove: (id: string): Promise<boolean> => ipcRenderer.invoke('assistantRemove', id),
    /** The stream of a turn's events. Returns the way to stop listening. */
    onEvent: (listener: (envelope: unknown) => void): (() => void) => {
      const wrapped = (_event: unknown, envelope: unknown) => listener(envelope)
      ipcRenderer.on('assistant:event', wrapped)
      return () => void ipcRenderer.removeListener('assistant:event', wrapped)
    },
    /** What the main process asks of the renderer's models; `answer` says how it went. */
    onAct: (listener: (request: { id: string; kind: string; args: unknown }) => Promise<unknown>): (() => void) => {
      const wrapped = (_event: unknown, request: { id: string; kind: string; args: unknown }) => {
        listener(request).then((value) => ipcRenderer.invoke('assistantActed', request.id, { value }), (error) => ipcRenderer.invoke('assistantActed', request.id, { error: String(error?.message ?? error), said: error?.said }))
      }
      ipcRenderer.on('assistant:act', wrapped)
      return () => void ipcRenderer.removeListener('assistant:act', wrapped)
    },
  },
})
