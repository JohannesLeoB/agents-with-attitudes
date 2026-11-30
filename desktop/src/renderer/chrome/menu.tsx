// The one menu: a panel of entries, and the host that opens it below a control or at the pointer.
import { Fragment, type MouseEvent, useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from 'react'
import { matches } from '../core/format'
import { t } from '../core/texts'
import { token } from '../core/format'
import { cx, Glyph } from './basics'
import { GlassPanel } from './tools'
import './menu.css'

export type MenuEntry =
  | { label: string; run?: () => void; checked?: boolean; signal?: boolean; disabled?: boolean; hint?: string; find?: boolean; more?: MenuEntry[] }
  | 'separator'

/**
 * The panel alone: entries, separators, ticks and hints. `onDone` runs before an entry's action.
 * Entries marked `find` are a long list: a filter field stands before the first of them and narrows only those.
 */
export function Menu({ entries, onDone }: { entries: MenuEntry[]; onDone?: () => void }) {
  const [needle, setNeedle] = useState('')
  const first = entries.findIndex((entry) => entry !== 'separator' && entry.find)
  return (
    <>
      {entries.map((entry, index) => (
        <Fragment key={index}>
          {index === first && (
            <input
              className="menu-filter"
              value={needle}
              placeholder={t('chrome.filter')}
              aria-label={t('chrome.filter')}
              spellCheck={false}
              onChange={(event) => setNeedle(event.target.value)}
            />
          )}
          {entry === 'separator' ? (
            <hr />
          ) : (
            (!entry.find || matches(needle, entry.label)) && (
              <button
                role="menuitem"
                className={cx(entry.signal && 'signal')}
                disabled={entry.disabled}
                onClick={() => {
                  onDone?.()
                  entry.run?.()
                }}
                onContextMenu={
                  entry.more &&
                  ((event) => {
                    event.preventDefault()
                    showMenuAt(event.clientX, event.clientY, entry.more!)
                  })
                }
              >
                <span>{entry.label}</span>
                {entry.hint && <small>{entry.hint}</small>}
                {entry.checked && <Glyph icon="check" small />}
                {entry.more && (
                  <span
                    className="menu-more"
                    role="button"
                    aria-label={t('chrome.more')}
                    onClick={(event) => {
                      event.stopPropagation()
                      const box = event.currentTarget.getBoundingClientRect()
                      showMenuAt(box.left, box.bottom + token('--size-4'), entry.more!)
                    }}
                  >
                    <Glyph icon="chevron" small />
                  </span>
                )}
              </button>
            )
          )}
        </Fragment>
      ))}
    </>
  )
}

type Open = { x: number; y: number; entries: MenuEntry[]; dismissed?: () => void } | null
let current: Open = null
const listeners = new Set<() => void>()

const show = (next: Open) => {
  current = next
  listeners.forEach((listener) => listener())
}

/** Closes without an entry having been chosen. */
const cancel = (menu: NonNullable<Open>) => {
  show(null)
  menu.dismissed?.()
}

/** Opens below the clicked control, or at the pointer for a right click. */
export function showMenu(event: MouseEvent, entries: MenuEntry[]) {
  event.preventDefault()
  event.stopPropagation()
  if (event.type === 'contextmenu') return show({ x: event.clientX, y: event.clientY, entries })
  const box = (event.currentTarget as HTMLElement).getBoundingClientRect()
  const gap = token('--size-4')
  show({ x: box.left, y: box.bottom + gap, entries })
}

/** A small chevron beside a button: it opens the menu of the other ways to do what the button does (the button itself does it at once). */
export function MenuChevron({ help, entries }: { help: string; entries: MenuEntry[] }) {
  return (
    <button className="menu-chevron" title={help} aria-label={help} onClick={(event) => showMenu(event, entries)}>
      <Glyph icon="chevron" small />
    </button>
  )
}

/** Opens at a place; `dismissed` runs when the menu is closed without an entry (a click beside it, Escape). */
export const showMenuAt = (x: number, y: number, entries: MenuEntry[], dismissed?: () => void) => show({ x, y, entries, dismissed })

/** Mounted once in the window. Keeps the menu inside the window, arrows move, Escape closes. */
export function MenuHost() {
  const menu = useSyncExternalStore(
    (listener) => {
      listeners.add(listener)
      return () => void listeners.delete(listener)
    },
    () => current,
  )
  const node = useRef<HTMLDivElement>(null)
  const [at, setAt] = useState({ x: 0, y: 0 })

  useLayoutEffect(() => {
    if (!menu || !node.current) return
    const edge = token('--size-8')
    const { offsetWidth, offsetHeight } = node.current
    setAt({
      x: Math.max(edge, Math.min(menu.x, innerWidth - offsetWidth - edge)),
      y: Math.max(edge, Math.min(menu.y, innerHeight - offsetHeight - edge)),
    })
    ;(node.current.querySelector<HTMLElement>('.menu-filter') ?? node.current).focus()
  }, [menu])

  // While a menu is open, everything beside it is out of the accessibility tree and out of the tab order: a click or a key
  // from assistive technology can only reach the menu.
  useEffect(() => {
    if (!menu || !node.current) return
    const aside = [...(node.current.parentElement?.children ?? [])].filter(
      (element): element is HTMLElement => element instanceof HTMLElement && element !== node.current && !element.classList.contains('veil'),
    )
    aside.forEach((element) => (element.inert = true))
    return () => aside.forEach((element) => (element.inert = false))
  }, [menu])

  useEffect(() => {
    if (!menu) return
    const key =(event: KeyboardEvent) => {
      // The filter field keeps its own typing; Escape and the arrows still belong to the menu.
      const filtering = (event.target as HTMLElement).classList.contains('menu-filter')
      if (filtering && event.key !== 'Escape' && event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return
      event.stopPropagation()
      if (event.key === 'Escape') return cancel(menu)
      if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return
      event.preventDefault()
      const buttons = [...node.current!.querySelectorAll<HTMLButtonElement>('button:not(:disabled)')]
      const step = event.key === 'ArrowDown' ? 1 : -1
      const index = buttons.indexOf(document.activeElement as HTMLButtonElement)
      buttons[(index + step + buttons.length) % buttons.length]?.focus()
    }
    addEventListener('keydown', key, true)
    return () => removeEventListener('keydown', key, true)
  }, [menu])

  if (!menu) return null
  return (
    <>
      <div className="veil" onPointerDown={() => cancel(menu)} />
      <div className="menu-float" role="menu" tabIndex={-1} ref={node} style={{ left: at.x, top: at.y }}>
        <GlassPanel className="menu-panel">
          <Menu entries={menu.entries} onDone={() => show(null)} />
        </GlassPanel>
      </div>
    </>
  )
}
