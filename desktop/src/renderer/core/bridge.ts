// The renderer reaches the user's data only through alfa://data and the preload bridge.
declare global {
  interface Window {
    alfaShell?: { pdf: (name: string) => Promise<string>; ready: () => void; saveWork: (name: string, text: string) => Promise<boolean> }
  }
}

async function json<T>(path: string): Promise<T> {
  const response = await fetch('alfa://data' + path)
  if (!response.ok) throw new Error(await response.text())
  return response.json()
}

export interface WorkEntry { name: string; modified: number }

export const listWorks = () => json<WorkEntry[]>('/works')
export const readWork = (name: string) => json<unknown>('/work?name=' + encodeURIComponent(name))
export const readSettings = (keys: string[]) => json<Record<string, unknown>>('/settings?keys=' + encodeURIComponent(keys.join(',')))
export const fileURL = (path: string) => 'alfa://data/file?path=' + encodeURIComponent(path)

export async function savePDF(name: string): Promise<string> {
  if (window.alfaShell) return window.alfaShell.pdf(name)
  window.print()
  return ''
}

export async function saveWork(name: string, data: unknown) {
  if (!window.alfaShell) throw new Error('no shell')
  await window.alfaShell.saveWork(name, JSON.stringify(data))
}

export const signalReady = () => window.alfaShell?.ready()
