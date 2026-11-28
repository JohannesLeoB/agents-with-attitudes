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
  saveDownload: (name: string, bytes: Uint8Array): Promise<string> => ipcRenderer.invoke('saveDownload', name, bytes),
})
