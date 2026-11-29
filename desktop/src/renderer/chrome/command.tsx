// The command menu: one search field over grouped rows, run from the keyboard.
import { useEffect, useRef, useState, type KeyboardEvent, type ReactNode } from 'react'
import { cx, Glyph, Kbd, type Icon } from './basics'
import { GlassPanel } from './tools'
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
  placeholder: string
  /** Shown when no group has a row. */
  empty: string
  /** The footer's word for the return key, e.g. "Select". */
  selectHint: string
  /** Called on Escape, on a click outside and before a row runs. */
  onClose: () => void
}

/**
 * A search sheet on glass: field on top, rows grouped under small headings, a footer naming the return key.
 * Arrow keys move through all groups, Enter runs the row, Escape closes. A row closes the menu first, then runs.
 * The caller filters: it passes the groups that answer the query, and the selection returns to the first row when the query changes.
 */
export function CommandMenu({ groups, query, onQuery, placeholder, empty, selectHint, onClose }: CommandMenuProps) {
  const shown = groups.filter((group) => group.items.length)
  const flat = shown.flatMap((group) => group.items)
  const [at, setAt] = useState(0)
  const list = useRef<HTMLDivElement>(null)
  const current = Math.min(at, Math.max(0, flat.length - 1))
  useEffect(() => setAt(0), [query])
  useEffect(() => {
    list.current?.querySelector('.selected')?.scrollIntoView({ block: 'nearest' })
  }, [current, query])
  const choose = (item?: CommandItem) => {
    if (!item) return
    onClose()
    item.run()
  }
  const keys = (event: KeyboardEvent) => {
    if (event.key === 'Escape') onClose()
    else if (event.key === 'Enter') choose(flat[current])
    else if (event.key === 'ArrowDown') setAt(Math.min(flat.length - 1, current + 1))
    else if (event.key === 'ArrowUp') setAt(Math.max(0, current - 1))
    else return
    event.preventDefault()
    event.stopPropagation()
  }
  let row = -1
  return (
    <>
      <div className="command-veil" onPointerDown={onClose} />
      <GlassPanel className="command-menu">
        <div role="dialog" aria-label={placeholder} className="command-body">
          <div className="command-field">
            <input
              autoFocus
              value={query}
              placeholder={placeholder}
              aria-label={placeholder}
              onChange={(event) => onQuery(event.target.value)}
              onKeyDown={keys}
            />
          </div>
          <div className="command-list" role="listbox" ref={list}>
            {!flat.length && <p className="command-empty">{empty}</p>}
            {shown.map((group, g) => (
              <div key={group.heading ?? g} className="command-group" role="group" aria-label={group.heading}>
                {group.heading && <h4 className="command-heading">{group.heading}</h4>}
                {group.items.map((item) => {
                  const index = ++row
                  return (
                    <button
                      key={item.id}
                      role="option"
                      aria-selected={index === current}
                      className={cx('command-row', index === current && 'selected')}
                      onPointerMove={() => index !== current && setAt(index)}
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
          <footer className="command-foot">
            <Kbd>↵</Kbd>
            {selectHint}
          </footer>
        </div>
      </GlassPanel>
    </>
  )
}
