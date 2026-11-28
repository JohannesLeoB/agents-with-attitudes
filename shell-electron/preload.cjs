const { contextBridge, ipcRenderer } = require('electron')

contextBridge.exposeInMainWorld('alfaShell', {
  name: 'Electron',
  pdf: (name) => ipcRenderer.invoke('pdf', name),
})
