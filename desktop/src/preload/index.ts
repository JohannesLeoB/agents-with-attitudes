import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('alfaShell', {
  pdf: (name: string): Promise<string> => ipcRenderer.invoke('pdf', name),
  ready: () => ipcRenderer.send('ready'),
  saveWork: (name: string, text: string): Promise<boolean> => ipcRenderer.invoke('saveWork', name, text),
  stashSetValue: (dataset: string, position: number, key: string, value: string | number | null): Promise<{ error?: { key: string; args: string[] } }> =>
    ipcRenderer.invoke('stashSetValue', dataset, position, key, value),
  stashSetQuantity: (dataset: string, position: number, target: number, who: string, text: string, reason: string): Promise<{ error?: { key: string; args: string[] } }> =>
    ipcRenderer.invoke('stashSetQuantity', dataset, position, target, who, text, reason),
  stashUndoStock: (dataset: string, position: number, who: string, undo: string, undoOf: string): Promise<{ error?: { key: string; args: string[] } }> =>
    ipcRenderer.invoke('stashUndoStock', dataset, position, who, undo, undoOf),
  stashAddItem: (dataset: string, name: string, preset: { group?: string; subgroup?: string; place?: string }): Promise<{ error?: { key: string; args: string[] }; position?: number }> =>
    ipcRenderer.invoke('stashAddItem', dataset, name, preset),
  stashDeleteItem: (dataset: string, position: number): Promise<{ error?: { key: string; args: string[] }; aside?: string }> =>
    ipcRenderer.invoke('stashDeleteItem', dataset, position),
  stashRestoreItem: (dataset: string, asideFile: string): Promise<{ error?: { key: string; args: string[] }; position?: number; was?: number }> =>
    ipcRenderer.invoke('stashRestoreItem', dataset, asideFile),
  settingsWrite: (key: string, value: unknown): Promise<{ error?: { key: string; args: string[] } }> =>
    ipcRenderer.invoke('settingsWrite', key, value),
  settingsSetPermission: (name: string, on: boolean): Promise<{ error?: { key: string; args: string[] } }> =>
    ipcRenderer.invoke('settingsSetPermission', name, on),
  projectsWrite: (rules: unknown, ref: unknown, old: unknown, next: unknown): Promise<{ error?: { key: string; args: string[] } }> =>
    ipcRenderer.invoke('projectsWrite', rules, ref, old, next),
  projectsCreate: (rules: unknown, draft: unknown): Promise<unknown> => ipcRenderer.invoke('projectsCreate', rules, draft),
  saveDownload: (name: string, bytes: Uint8Array): Promise<string> => ipcRenderer.invoke('saveDownload', name, bytes),
})
