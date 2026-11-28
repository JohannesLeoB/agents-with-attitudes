import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('alfaShell', {
  pdf: (name: string): Promise<string> => ipcRenderer.invoke('pdf', name),
  ready: () => ipcRenderer.send('ready'),
  saveWork: (name: string, text: string): Promise<boolean> => ipcRenderer.invoke('saveWork', name, text),
  stashSetValue: (dataset: string, position: number, key: string, value: string | number | null): Promise<boolean> =>
    ipcRenderer.invoke('stashSetValue', dataset, position, key, value),
  stashSetQuantity: (dataset: string, position: number, target: number, who: string, text: string, reason: string): Promise<boolean> =>
    ipcRenderer.invoke('stashSetQuantity', dataset, position, target, who, text, reason),
  saveDownload: (name: string, bytes: Uint8Array): Promise<string> => ipcRenderer.invoke('saveDownload', name, bytes),
})
