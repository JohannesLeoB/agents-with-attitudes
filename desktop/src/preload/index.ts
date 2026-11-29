import { contextBridge, ipcRenderer } from 'electron'
import type { Result } from '../shared/basics'

contextBridge.exposeInMainWorld('alfaShell', {
  pdf: (name: string): Promise<string> => ipcRenderer.invoke('pdf', name),
  ready: () => ipcRenderer.send('ready'),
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
  stashSetImage: (dataset: string, position: number, picture: { name: string; bytes: Uint8Array } | undefined): Promise<Result> =>
    ipcRenderer.invoke('stashSetImage', dataset, position, picture),
  stashImport: (dataset: string, fields: { id: string; name: string; type?: string }[], rows: { id: string; values: Record<string, string | number>; origin: string }[]): Promise<Result & { positions?: number[] }> =>
    ipcRenderer.invoke('stashImport', dataset, fields, rows),
  stashRenameDataset: (dataset: string, name: string): Promise<Result> =>
    ipcRenderer.invoke('stashRenameDataset', dataset, name),
  settingsWrite: (key: string, value: unknown): Promise<Result> =>
    ipcRenderer.invoke('settingsWrite', key, value),
  settingsSetPermission: (name: string, on: boolean): Promise<Result> =>
    ipcRenderer.invoke('settingsSetPermission', name, on),
  projectsWrite: (rules: unknown, ref: unknown, old: unknown, next: unknown): Promise<Result> =>
    ipcRenderer.invoke('projectsWrite', rules, ref, old, next),
  projectsCreate: (rules: unknown, draft: unknown): Promise<unknown> => ipcRenderer.invoke('projectsCreate', rules, draft),
  projectsRename: (rules: unknown, ref: unknown, change: unknown): Promise<unknown> => ipcRenderer.invoke('projectsRename', rules, ref, change),
  projectsChooseFolder: (): Promise<unknown> => ipcRenderer.invoke('projectsChooseFolder'),
  openFile: (file: string): Promise<boolean> => ipcRenderer.invoke('openFile', file),
  revealFile: (file: string): Promise<boolean> => ipcRenderer.invoke('revealFile', file),
  previewFile: (file: string): Promise<boolean> => ipcRenderer.invoke('previewFile', file),
  saveZip: (name: string, entries: { name: string; bytes: Uint8Array }[]): Promise<string> => ipcRenderer.invoke('saveZip', name, entries),
  saveDownload: (name: string, bytes: Uint8Array, ask: boolean): Promise<string> => ipcRenderer.invoke('saveDownload', name, bytes, ask),
})
