// Paper: what goes to the printer or into a PDF is put on one print-only sheet. The rest of the window stays off paper.
import { type ReactNode, useSyncExternalStore } from 'react'
import { flushSync } from 'react-dom'
import { pdfBytes, savePDF } from './bridge'
import { pageSize } from './paper'
import './print.css'

/** A page size in CSS terms, e.g. "297mm 210mm"; the paper chosen in the settings (A4 unless chosen), turned the way a letter stands, when left out. */
type Sheet = { content: ReactNode; page?: string }

let current: Sheet = { content: null }
const listeners = new Set<() => void>()

function show(next: Sheet) {
  current = { ...next, page: next.page ?? pageSize('portrait') }
  flushSync(() => listeners.forEach((listener) => listener()))
}

/** Waits until every picture on the sheet is decoded, so none is missing on paper. */
async function settled() {
  const pictures = [...document.querySelectorAll<HTMLImageElement>('.paper img')]
  await Promise.all(pictures.map((picture) => picture.decode().catch(() => undefined)))
}

/** Opens the system print dialog for the sheet. */
export async function print(content: ReactNode, page?: string) {
  show({ content, page })
  await settled()
  window.print()
}

/** Saves the sheet as a PDF (the app asks where; a browser prints instead). Returns the path, or '' when nothing was saved. */
export async function pdf(name: string, content: ReactNode, page?: string) {
  show({ content, page })
  await settled()
  return savePDF(name)
}

/** The sheet as PDF bytes, without a dialog (the app only; a browser gives nothing). */
export async function pdfBlob(content: ReactNode, page?: string) {
  show({ content, page })
  await settled()
  return pdfBytes()
}

export function Paper() {
  const sheet = useSyncExternalStore(
    (listener) => {
      listeners.add(listener)
      return () => void listeners.delete(listener)
    },
    () => current,
  )
  return (
    <div className="paper">
      {sheet.page && <style>{`@page { size: ${sheet.page}; margin: 0; }`}</style>}
      {sheet.content}
    </div>
  )
}
