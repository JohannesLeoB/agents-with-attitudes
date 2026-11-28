import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('alfaShell', {
  pdf: (name: string): Promise<string> => ipcRenderer.invoke('pdf', name),
  ready: () => ipcRenderer.send('ready'),
  saveWork: (name: string, text: string): Promise<boolean> => ipcRenderer.invoke('saveWork', name, text),
  saveDownload: (name: string, bytes: Uint8Array): Promise<string> => ipcRenderer.invoke('saveDownload', name, bytes),
})
