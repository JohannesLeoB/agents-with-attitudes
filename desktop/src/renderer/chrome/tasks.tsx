// Rows of a project: things to tick off and the folder tree.
import { type CSSProperties, type DragEvent, type MouseEvent, type ReactNode, useState } from 'react'
import { cx, Glyph, type Icon, SymbolButton } from './basics'
import './tasks.css'

export type Due = { value: string; label: string; empty?: boolean; late?: boolean; onChange: (value: string) => void }

/** A thing to tick off: a round box (a task; `state` is where it stands) or a diamond (a milestone), the title with its date under it, and a remove button. A date that is not set stays hidden until the row is hovered. */
export function CheckRow({ title, state, done, diamond, due, onToggle, onRemove, removeHelp }: {
  title: string
  state?: string
  done: boolean
  diamond?: boolean
  due: Due
  onToggle: () => void
  onRemove?: () => void
  removeHelp?: string
}) {
  return (
    <div className={cx('check-row', done && 'done')}>
      <button role="checkbox" aria-checked={done} aria-label={title} className={cx('check', state, diamond && 'diamond')} onClick={onToggle}>
        {done && <Glyph icon="check" small />}
      </button>
      <div>
        <span>{title}</span>
        <input
          type="date"
          className={cx('due', due.empty && 'empty', due.late && 'late')}
          aria-label={due.label}
          value={due.value}
          onChange={(event) => due.onChange(event.target.value)}
        />
      </div>
      {onRemove && <SymbolButton icon="close" help={removeHelp ?? ''} bare onClick={onRemove} />}
    </div>
  )
}

/** A row of a folder tree, set in one step per level of `depth`: a mark, the name (it wraps anywhere, a file name has no spaces), and what belongs to the entry. With `onFiles` the row takes files dropped on it. */
export function TreeRow({ depth, icon, name, note, onOpen, onFiles, onMenu, children }: {
  depth: number
  icon: Icon
  name: string
  note?: string
  onOpen?: () => void
  onFiles?: (files: File[]) => void
  onMenu?: (event: MouseEvent) => void
  children?: ReactNode
}) {
  const [over, setOver] = useState(false)
  const drop = onFiles && {
    onDragOver: (event: DragEvent) => {
      event.preventDefault()
      setOver(true)
    },
    onDragLeave: () => setOver(false),
    onDrop: (event: DragEvent) => {
      event.preventDefault()
      setOver(false)
      onFiles(Array.from(event.dataTransfer.files))
    },
  }
  return (
    <div className={cx('tree-row', over && 'over')} style={{ '--depth': depth } as CSSProperties} onContextMenu={onMenu} {...drop}>
      <Glyph icon={icon} />
      <span title={name} onClick={onOpen}>
        {name}
      </span>
      {note !== undefined && <small>{note}</small>}
      {children}
    </div>
  )
}
