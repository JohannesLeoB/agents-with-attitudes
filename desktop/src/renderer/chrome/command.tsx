// The command menu: one search field over grouped rows, run from the keyboard.
import {
  useId,
  useLayoutEffect,
  useRef,
  useState,
  type ChangeEvent,
  type KeyboardEvent,
  type MouseEvent,
  type PointerEvent,
  type ReactNode,
} from 'react'
import { Glyph, Kbd, type Icon } from './basics'
import { GlassPanel } from './tools'
import './menu.css'
import './command.css'

export type CommandItem = {
  id: string
  /** The glyph at the row's start. */
  icon?: Icon
  /** A sign at the row's start instead of a glyph, e.g. a Mark. */
  mark?: ReactNode
  label: string
  /** A quieter second text after the label. */
  detail?: string
  /** A value at the row's end, set in the code face, e.g. a shortcut. */
  trailing?: string
  run: () => void
}
export type CommandGroup = { heading?: string; items: CommandItem[] }

export type CommandMenuProps = {
  groups: CommandGroup[]
  query: string
  onQuery: (query: string) => void
  /** The field's placeholder; also names the dialog and the list for a screen reader. */
  placeholder: string
  /** Said when no group has a row. */
  empty: string
  /** The footer's word for the return key, e.g. "Select". */
  selectHint: string
  /** Called on Escape, on ⌘K or Ctrl+K, on a click outside and before a row runs. */
  onClose: () => void
}

/** ⌘K or Ctrl+K: the chord that opens the command menu and, pressed inside it, closes it. */
export const isCommandKey = (event: { key: string; metaKey: boolean; ctrlKey: boolean }) =>
  (event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k'

/**
 * A search sheet on glass over a dimming veil: field on top, rows grouped under small headings, a footer naming the return key.
 * Focus stays in the field while the menu is open and goes back where it was when it closes. No key reaches the page behind:
 * arrows move through all groups, Enter runs the row, Escape or the opening chord closes. A row closes the menu first, then runs.
 * The caller filters: it passes the groups that answer the query; typing returns the selection to the first row.
 */
export function CommandMenu({ groups, query, onQuery, placeholder, empty, selectHint, onClose }: CommandMenuProps) {
  const shown = groups.filter((group) => group.items.length)
  const flat = shown.flatMap((group) => group.items)
  const [at, setAt] = useState(0)
  const current = Math.min(at, Math.max(0, flat.length - 1))
  const selected = flat[current]
  const field = useRef<HTMLInputElement>(null)
  const list = useRef<HTMLDivElement>(null)
  const pointer = useRef<{ x: number; y: number }>(null)
  const id = useId()
  const listId = `${id}-list`
  const optionId = (item: CommandItem) => `${id}-${encodeURIComponent(item.id)}`

  useLayoutEffect(() => {
    const before = document.activeElement
    field.current?.focus()
    return () => {
      if (before instanceof HTMLElement && before.isConnected) before.focus({ preventScroll: true })
    }
  }, [])

  /** Scrolls a row into view; the first row scrolls the list to its top, the first row of a group brings its heading along. */
  const reveal = (index: number) => {
    const box = list.current
    if (!box) return
    if (index === 0) return void (box.scrollTop = 0)
    const row = box.querySelectorAll('[role="option"]')[index]
    const heading = row?.previousElementSibling
    if (heading?.classList.contains('command-heading')) heading.scrollIntoView({ block: 'nearest' })
    row?.scrollIntoView({ block: 'nearest' })
  }
  const step = (by: number) => {
    const next = Math.max(0, Math.min(flat.length - 1, current + by))
    setAt(next)
    reveal(next)
  }
  const type = (event: ChangeEvent<HTMLInputElement>) => {
    setAt(0)
    if (list.current) list.current.scrollTop = 0
    onQuery(event.target.value)
  }
  const choose = (item?: CommandItem) => {
    if (!item) return
    onClose()
    item.run()
  }

  const keys = (event: KeyboardEvent) => {
    event.stopPropagation()
    if (event.nativeEvent.isComposing) return
    if (event.key === 'Escape') onClose()
    else if (isCommandKey(event)) {
      if (!event.repeat) onClose()
    } else if (event.key === 'Enter') choose(selected)
    else if (event.key === 'ArrowDown') step(1)
    else if (event.key === 'ArrowUp') step(-1)
    // Tab stays: the field is the menu's only stop.
    else if (event.key !== 'Tab') return
    event.preventDefault()
  }
  // A press on a row, a heading or the footer leaves focus in the field.
  const hold = (event: MouseEvent) => {
    if (event.target !== field.current) event.preventDefault()
  }
  // Only a pointer that really moved selects the row under it: the first event sets the mark to compare with,
  // and a list scrolling or opening under a still pointer selects nothing.
  const hover = (event: PointerEvent) => {
    const last = pointer.current
    pointer.current = { x: event.clientX, y: event.clientY }
    if (!last || (last.x === event.clientX && last.y === event.clientY)) return
    const row = (event.target as Element).closest<HTMLElement>('[role="option"]')
    if (row) setAt(Number(row.dataset.index))
  }

  let row = -1
  return (
    <>
      <div className="veil dim" onPointerDown={onClose} />
      <GlassPanel className="command-menu">
        <div
          role="dialog"
          aria-modal="true"
          aria-label={placeholder}
          className="command-body"
          onKeyDown={keys}
          onMouseDown={hold}
          onPointerMove={hover}
        >
          <div className="command-field">
            <input
              ref={field}
              role="combobox"
              aria-expanded={flat.length > 0}
              aria-controls={listId}
              aria-activedescendant={selected && optionId(selected)}
              aria-autocomplete="list"
              aria-label={placeholder}
              value={query}
              placeholder={placeholder}
              onChange={type}
            />
          </div>
          <div className="command-list" ref={list}>
            <div role="listbox" id={listId} aria-label={placeholder}>
              {shown.map((group, g) => (
                <div key={group.heading ?? g} className="command-group" role="group" aria-label={group.heading}>
                  {group.heading && (
                    <h4 className="command-heading" aria-hidden="true">
                      {group.heading}
                    </h4>
                  )}
                  {group.items.map((item) => {
                    const index = ++row
                    return (
                      <button
                        key={item.id}
                        id={optionId(item)}
                        role="option"
                        tabIndex={-1}
                        aria-selected={index === current}
                        data-index={index}
                        className="command-row"
                        onClick={() => choose(item)}
                      >
                        <span className="command-lead">{item.mark ?? (item.icon && <Glyph icon={item.icon} />)}</span>
                        <span className="command-label">{item.label}</span>
                        {item.detail && <span className="command-detail">{item.detail}</span>}
                        {item.trailing && <span className="command-trailing">{item.trailing}</span>}
                      </button>
                    )
                  })}
                </div>
              ))}
            </div>
            <p className="command-empty" role="status" aria-live="polite">
              {flat.length ? null : empty}
            </p>
          </div>
          <footer className="command-foot">
            <Kbd>↵</Kbd>
            {selectHint}
          </footer>
        </div>
      </GlassPanel>
    </>
  )
}
