// The one menu: a panel of entries, and the host that opens it below a control or at the pointer.
import { type MouseEvent, useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from 'react'
import { token } from '../core/token'
import { cx, Glyph } from './basics'
import { GlassPanel } from './tools'
import './menu.css'

export type MenuEntry =
  | { label: string; run?: () => void; checked?: boolean; signal?: boolean; disabled?: boolean; hint?: string }
  | 'separator'

/** The panel alone: entries, separators, ticks and hints. `onDone` runs before an entry's action. */
export const Menu = ({ entries, onDone }: { entries: MenuEntry[]; onDone?: () => void }) => (
  <>
    {entries.map((entry, index) =>
      entry === 'separator' ? (
        <hr key={index} />
      ) : (
        <button
          key={index}
          role="menuitem"
          className={cx(entry.signal && 'signal')}
          disabled={entry.disabled}
          onClick={() => {
            onDone?.()
            entry.run?.()
          }}
        >
          <span>{entry.label}</span>
          {entry.hint && <small>{entry.hint}</small>}
          {entry.checked && <Glyph icon="check" small />}
        </button>
      ),
    )}
  </>
)

type Open = { x: number; y: number; entries: MenuEntry[] } | null
let current: Open = null
const listeners = new Set<() => void>()

const show = (next: Open) => {
  current = next
  listeners.forEach((listener) => listener())
}

/** Opens below the clicked control, or at the pointer for a right click. */
export function showMenu(event: MouseEvent, entries: MenuEntry[]) {
  event.preventDefault()
  event.stopPropagation()
  if (event.type === 'contextmenu') return show({ x: event.clientX, y: event.clientY, entries })
  const box = (event.currentTarget as HTMLElement).getBoundingClientRect()
  const gap = token('--spacing-step4')
  show({ x: box.left, y: box.bottom + gap, entries })
}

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
    const edge = token('--size-menuEdge')
    const { offsetWidth, offsetHeight } = node.current
    setAt({
      x: Math.max(edge, Math.min(menu.x, innerWidth - offsetWidth - edge)),
      y: Math.max(edge, Math.min(menu.y, innerHeight - offsetHeight - edge)),
    })
    node.current.focus()
  }, [menu])

  useEffect(() => {
    if (!menu) return
    const key = (event: KeyboardEvent) => {
      event.stopPropagation()
      if (event.key === 'Escape') return show(null)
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
      <div className="veil" onPointerDown={() => show(null)} />
      <div className="menu-float" role="menu" tabIndex={-1} ref={node} style={{ left: at.x, top: at.y }}>
        <GlassPanel className="menu-panel">
          <Menu entries={menu.entries} onDone={() => show(null)} />
        </GlassPanel>
      </div>
    </>
  )
}
