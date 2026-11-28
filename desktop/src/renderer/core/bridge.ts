// The one seam to the machine. In the app, the renderer reaches the user's data only through alfa://data and the preload bridge.
// In a plain browser (previews, checks) the same calls run on the sample world in acceptance/world, kept in the browser's store.
import { get, set } from 'idb-keyval'

declare global {
  interface Window {
    alfaShell?: {
      pdf: (name: string) => Promise<string>
      ready: () => void
      saveWork: (name: string, text: string) => Promise<boolean>
      saveDownload: (name: string, bytes: Uint8Array) => Promise<string>
    }
  }
}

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

export async function saveWork(name: string, data: unknown) {
  if (inApp()) return void (await window.alfaShell!.saveWork(name, JSON.stringify(data)))
  const kept = await keptWorks()
  await set('works', { ...kept, [name]: { data, modified: Date.now() } })
}

/** Settings the Swift app keeps in alfa.sqlite. A browser has none. */
export async function readSettings(keys: string[]): Promise<Record<string, unknown>> {
  if (!inApp()) return {}
  return json<Record<string, unknown>>('/settings?keys=' + encodeURIComponent(keys.join(',')))
}

export const fileURL = (path: string) => 'alfa://data/file?path=' + encodeURIComponent(path)

/** Saves the page's print form as a PDF where the user chooses; returns the path, or '' when cancelled. A browser prints instead. */
export async function savePDF(name: string): Promise<string> {
  if (inApp()) return window.alfaShell!.pdf(name)
  window.print()
  return ''
}

export const signalReady = () => window.alfaShell?.ready()

/** Writes a file into Downloads (a number is added when the name is taken) and returns its path. In a browser it downloads instead. */
export async function saveDownload(name: string, blob: Blob): Promise<string> {
  if (inApp()) return window.alfaShell!.saveDownload(name, new Uint8Array(await blob.arrayBuffer()))
  const link = Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: name })
  link.click()
  window.setTimeout(() => URL.revokeObjectURL(link.href), 1000)
  return name
}
