// Makes files for answers: a PDF from HTML or markdown through the same print path as the rest of the app (printToPDF), a PNG from an SVG or an HTML
// snippet through a window nobody sees. The windows run no script and load nothing from the
// network: what the model wrote is drawn, not run.
import { app, BrowserWindow, session } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import { pathToFileURL } from 'node:url'
import { markdownToHtml } from '../shared/markdown'

const partition = 'assistant-render'
/** The page files the windows are showing: the only `file://` address a render window may load. A page the model wrote cannot reach any other file of the machine. */
const pages = new Set<string>()

function quiet() {
  const ses = session.fromPartition(partition)
  if (!(ses as unknown as { __quiet?: boolean }).__quiet) {
    ses.webRequest.onBeforeRequest((details, callback) => callback({ cancel: !(details.url.startsWith('data:') || pages.has(details.url)) }))
    ;(ses as unknown as { __quiet: boolean }).__quiet = true
  }
  return ses
}

/** Runs `work` on a window that shows `html` with scripts off and the network closed. */
async function onPage<T>(html: string, size: { width: number; height: number }, work: (window: BrowserWindow) => Promise<T>): Promise<T> {
  const file = path.join(app.getPath('temp'), `alfa-render-${process.pid}-${Date.now()}-${Math.random().toString(36).slice(2)}.html`)
  fs.writeFileSync(file, html)
  const address = pathToFileURL(file).href
  pages.add(address)
  const window = new BrowserWindow({
    show: false, width: size.width, height: size.height, useContentSize: true, backgroundColor: '#ffffff',
    webPreferences: { sandbox: true, javascript: false, session: quiet(), backgroundThrottling: false },
  })
  try {
    await window.loadFile(file)
    return await work(window)
  } finally {
    window.destroy()
    pages.delete(address)
    fs.rmSync(file, { force: true })
  }
}

const sheetStyle = `
  @page { size: A4; margin: 18mm 16mm }
  body { font: 11pt/1.5 -apple-system, "Helvetica Neue", Arial, sans-serif; color: #171717; margin: 0 }
  h1, h2, h3 { line-height: 1.25; margin: 1.4em 0 .5em } h1 { font-size: 20pt } h2 { font-size: 15pt } h3 { font-size: 12pt }
  table { border-collapse: collapse; width: 100%; margin: 1em 0 } th, td { border-bottom: .5pt solid #d9d9d9; padding: 4pt 6pt; text-align: left; vertical-align: top } th { font-weight: 600 }
  pre, code { font-family: ui-monospace, Menlo, monospace; font-size: 9.5pt } pre { background: #f5f5f5; padding: 8pt; white-space: pre-wrap }
  blockquote { margin: 1em 0; padding-left: 10pt; border-left: 2pt solid #d9d9d9; color: #4d4d4d } a { color: inherit }
`

/** The page for a PDF: markdown becomes HTML, HTML stays as written; either way inside one document with print styles. */
export function pageOf(source: string, format: 'html' | 'markdown', title: string): string {
  const body = format === 'markdown' ? markdownToHtml(source) : source
  if (format === 'html' && /<html[\s>]/i.test(source)) return source
  const escaped = title.replace(/&/g, '&amp;').replace(/</g, '&lt;')
  return `<!doctype html><html><head><meta charset="utf-8"><title>${escaped}</title><style>${sheetStyle}</style></head><body>${body}</body></html>`
}

export async function pdf(source: string, format: 'html' | 'markdown', title: string, landscape = false): Promise<Uint8Array> {
  return onPage(pageOf(source, format, title), { width: 794, height: 1123 }, (window) =>
    window.webContents.printToPDF({ pageSize: 'A4', landscape, printBackground: true, preferCSSPageSize: true, margins: { top: 0, bottom: 0, left: 0, right: 0 } }))
}

/** The size an SVG asks for (width and height, else its viewBox), in pixels. */
export function sizeOfSvg(svg: string): { width: number; height: number } | undefined {
  const head = /<svg\b[^>]*>/i.exec(svg)?.[0] ?? ''
  const unit = (value: string | undefined) => {
    const match = /^([\d.]+)\s*(mm|cm|in|pt|px)?$/.exec(value?.trim() ?? '')
    if (!match) return undefined
    const factor = { mm: 96 / 25.4, cm: 96 / 2.54, in: 96, pt: 96 / 72, px: 1 }[(match[2] ?? 'px') as 'mm']
    return Number(match[1]) * factor
  }
  const width = unit(/\swidth="([^"]+)"/.exec(head)?.[1])
  const height = unit(/\sheight="([^"]+)"/.exec(head)?.[1])
  if (width && height) return { width: Math.round(width), height: Math.round(height) }
  const box = /viewBox="\s*[-\d.]+[ ,]+[-\d.]+[ ,]+([\d.]+)[ ,]+([\d.]+)\s*"/.exec(head)
  return box ? { width: Math.round(Number(box[1])), height: Math.round(Number(box[2])) } : undefined
}

/** The picture has as many pixels as the display gives the window (twice the size on a Retina display). */
export async function png(source: string, kind: 'svg' | 'html', size: { width: number; height: number }): Promise<Uint8Array> {
  const page = kind === 'svg'
    ? `<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;background:#fff}svg{display:block;width:${size.width}px;height:${size.height}px}</style></head><body>${source}</body></html>`
    : /<html[\s>]/i.test(source) ? source : `<!doctype html><html><head><meta charset="utf-8"><style>body{margin:0;font:14px/1.5 -apple-system,"Helvetica Neue",Arial,sans-serif;color:#171717}</style></head><body>${source}</body></html>`
  return onPage(page, size, async (window) => {
    await new Promise((resolve) => setTimeout(resolve, 60))
    return new Uint8Array((await window.webContents.capturePage()).toPNG())
  })
}
