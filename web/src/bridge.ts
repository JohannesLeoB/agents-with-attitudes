// One door to the shell: both shells serve the app and the data under the alfa:// scheme.
// Electron answers through protocol.handle, the Swift shell through a WKURLSchemeHandler.

export interface WorkEntry { name: string; modified: number }

declare global {
  interface Window {
    alfaShell?: { name: string; pdf: (name: string) => Promise<string> }
    webkit?: { messageHandlers?: Record<string, { postMessage: (body: unknown) => Promise<unknown> | void }> }
  }
}

export const shellName = () => window.alfaShell?.name ?? (window.webkit?.messageHandlers?.pdf ? 'WebKit (Swift-Hülle)' : 'Browser')

export async function listWorks(): Promise<WorkEntry[]> {
  const response = await fetch('alfa://data/works')
  if (!response.ok) throw new Error(await response.text())
  return response.json()
}

export async function readWork(name: string): Promise<unknown> {
  const response = await fetch('alfa://data/work?name=' + encodeURIComponent(name))
  if (!response.ok) throw new Error(await response.text())
  return response.json()
}

export const fileURL = (path: string) => 'alfa://data/file?path=' + encodeURIComponent(path)

export async function savePDF(name: string): Promise<string> {
  if (window.alfaShell) return window.alfaShell.pdf(name)
  const handler = window.webkit?.messageHandlers?.pdf
  if (handler) return String((await handler.postMessage(name)) ?? '')
  window.print()
  return ''
}
