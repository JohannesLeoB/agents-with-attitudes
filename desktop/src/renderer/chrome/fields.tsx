// Settings rows and their controls: value field, toggle, segments, choice, add row, block heads.
import { type ReactNode, useEffect, useRef, useState } from 'react'
import { t } from '../core/texts'
import { cx, Glyph, SymbolButton, TextButton } from './basics'
import { showMenu } from './menu'
import './fields.css'

/** One row of settings: label (and an optional `sub` line) on the left, the control on the right. When it gets narrow, the value moves under the label. */
export const FieldRow = ({ label, sub, children }: { label: ReactNode; sub?: ReactNode; children?: ReactNode }) => (
  <div className="field-row">
    <div className="field-label">
      {label}
      {sub && <small>{sub}</small>}
    </div>
    {children && <div className="field-value">{children}</div>}
  </div>
)

export type ValueFieldProps = {
  value: string
  prompt?: string
  label?: string
  type?: 'text' | 'date' | 'number'
  wide?: boolean
  onChange: (value: string) => void
}

/** Commits on Return or when leaving the field; Escape puts the old value back. */
export const ValueField = ({ value, prompt, label, type = 'text', wide, onChange }: ValueFieldProps) => (
  <input
    key={value}
    type={type}
    className={cx('value-field', wide && 'wide', !value && 'empty')}
    defaultValue={value}
    placeholder={prompt}
    aria-label={label ?? prompt}
    spellCheck={false}
    onKeyDown={(event) => {
      if (event.key === 'Escape') event.currentTarget.value = value
      if (event.key === 'Enter' || event.key === 'Escape') event.currentTarget.blur()
    }}
    onBlur={(event) => event.target.value !== value && onChange(event.target.value)}
  />
)

/** A value that is only read, on the right of a field row. */
export const ValueText = ({ children }: { children: ReactNode }) => <span className="value-text">{children}</span>

/** Switch for on and off. It acts at once, without asking. */
export const Toggle = ({ on, label, onChange }: { on: boolean; label: string; onChange: (on: boolean) => void }) => (
  <button role="switch" aria-checked={on} aria-label={label} className={cx('toggle', on && 'on')} onClick={() => onChange(!on)}>
    <i />
  </button>
)

/** Two to four equal options. `plate`: the quiet form for glass and tools. */
export function Segmented<T extends string>({
  options,
  value,
  onChange,
  plate,
}: {
  options: [T, string][]
  value: T
  onChange: (value: T) => void
  plate?: boolean
}) {
  return (
    <div className={cx('segmented', plate && 'plate')} role="radiogroup">
      {options.map(([id, label]) => (
        <button key={id} role="radio" aria-checked={id === value} className={cx(id === value && 'on')} onClick={() => onChange(id)}>
          {label}
        </button>
      ))}
    </div>
  )
}

/** More options than segments hold: the chosen one on a pill, the rest in a menu. */
export function Choice<T extends string>({
  options,
  value,
  onChange,
  label,
  text,
}: {
  options: [T, string][]
  value: T
  onChange: (value: T) => void
  label?: string
  /** Shown on the pill instead of the chosen option, e.g. a prompt to pick from a list. */
  text?: string
}) {
  const shown = text ?? options.find(([id]) => id === value)?.[1] ?? value
  return (
    <button
      className="choice"
      aria-label={label}
      onClick={(event) =>
        showMenu(
          event,
          options.map(([id, name]) => ({ label: name, checked: id === value, run: () => onChange(id) })),
        )
      }
    >
      <span>{shown || '—'}</span>
      <Glyph icon="chevron" small />
    </button>
  )
}

/** A field to type a new entry and its add button; Return adds. */
export function AddRow({ prompt, action, add }: { prompt: string; action?: string; add: (text: string) => void }) {
  const [text, setText] = useState('')
  const run = () => {
    if (!text.trim()) return
    add(text.trim())
    setText('')
  }
  return (
    <div className="add-row">
      <input
        value={text}
        placeholder={prompt}
        aria-label={prompt}
        onChange={(event) => setText(event.target.value)}
        onKeyDown={(event) => event.key === 'Enter' && run()}
      />
      <TextButton disabled={!text.trim()} onClick={run}>
        {action ?? t('chrome.add')}
      </TextButton>
    </div>
  )
}

/** Quiet head over a block of rows. */
export const BlockHead = ({ children }: { children: ReactNode }) => <h4 className="block-head">{children}</h4>
/** A quiet note under a block of rows. */
export const BlockNote = ({ children }: { children: ReactNode }) => <p className="block-note">{children}</p>
/** A row of buttons that wraps. */
export const Buttons = ({ children }: { children: ReactNode }) => <div className="buttons">{children}</div>

/** A quiet head over a group of rows; with `onToggle` it folds the group and shows a chevron. */
export const SectionHead = ({ children, note, open, onToggle }: { children: ReactNode; note?: ReactNode; open?: boolean; onToggle?: () => void }) => (
  <div className={cx('section-head', !!onToggle && 'foldable')} onClick={onToggle}>
    <span>{children}</span>
    {note !== undefined && <span>{note}</span>}
    {onToggle && (
      <span className={cx('fold-chevron', open && 'open')}>
        <Glyph icon="down" small />
      </span>
    )}
  </div>
)

/** A section that folds: its head and, while open, its rows. */
export const Fold = ({ label, note, open = true, onToggle, children }: {
  label: ReactNode
  note?: ReactNode
  open?: boolean
  onToggle?: () => void
  children: ReactNode
}) => (
  <section className="fold">
    <SectionHead note={note} open={open} onToggle={onToggle}>
      {label}
    </SectionHead>
    {open && children}
  </section>
)

/** A sentence that explains or warns, inside a lane. */
export const Hint = ({ children }: { children: ReactNode }) => <p className="hint">{children}</p>

/** A number with its unit, right-aligned. Return or leaving commits, Escape restores; a comma counts as decimal point. */
export function NumberField({ value, placeholder, unit, label, onCommit }: {
  value: number | undefined
  placeholder?: number
  unit?: string
  label: string
  onCommit: (value: number | undefined) => void
}) {
  const shown = value === undefined ? '' : String(value)
  const [text, setText] = useState(shown)
  const picked = useRef(false)
  useEffect(() => setText(shown), [shown])
  const commit = () => {
    const parsed = text.trim() === '' ? undefined : Number(text.replace(/\./g, '').replace(',', '.'))
    if (parsed === undefined || Number.isFinite(parsed)) {
      if (parsed !== value) onCommit(parsed)
    } else setText(shown)
  }
  return (
    <span className="number-field">
      <input
        inputMode="numeric"
        aria-label={label}
        value={text}
        placeholder={placeholder === undefined ? '' : String(placeholder)}
        onChange={(event) => setText(event.target.value)}
        onBlur={commit}
        onFocus={(event) => {
          picked.current = true
          event.target.select()
        }}
        onMouseUp={(event) => {
          if (picked.current) event.preventDefault()
          picked.current = false
        }}
        onKeyDown={(event) => {
          if (event.key === 'Escape') setText(shown)
          if (event.key === 'Enter' || event.key === 'Escape') event.currentTarget.blur()
        }}
      />
      {unit && <small>{unit}</small>}
    </span>
  )
}

/**
 * Minus, value, plus for a count. The value never leaves `min`..`max`; at either end the matching button rests.
 * It is one adjustable slider for assistive technology: arrow keys step, the buttons are left out of the tab order.
 */
export function Stepper({ value, min = 0, max = Number.MAX_SAFE_INTEGER, label, onChange }: {
  value: number
  min?: number
  max?: number
  /** Accessible name of the count, e.g. "Shelves". */
  label: string
  onChange: (value: number) => void
}) {
  const step = (by: number) => {
    const next = Math.min(Math.max(value + by, min), max)
    if (next !== value) onChange(next)
  }
  return (
    <span
      className="stepper"
      role="slider"
      tabIndex={0}
      aria-label={label}
      aria-valuenow={value}
      aria-valuemin={min}
      aria-valuemax={max < Number.MAX_SAFE_INTEGER ? max : undefined}
      onKeyDown={(event) => {
        const by = event.key === 'ArrowUp' || event.key === 'ArrowRight' ? 1 : event.key === 'ArrowDown' || event.key === 'ArrowLeft' ? -1 : 0
        if (!by) return
        event.preventDefault()
        step(by)
      }}
    >
      <SymbolButton icon="minus" help={t('chrome.count.less')} tabIndex={-1} disabled={value <= min} onClick={() => step(-1)} />
      <span className="stepper-value">{value}</span>
      <SymbolButton icon="plus" help={t('chrome.count.more')} tabIndex={-1} disabled={value >= max} onClick={() => step(1)} />
    </span>
  )
}

/** A line of text edited in place; Return or leaving commits, Escape restores. */
export function TextField({ value, label, placeholder, onCommit }: { value: string; label: string; placeholder?: string; onCommit: (value: string) => void }) {
  const [text, setText] = useState(value)
  useEffect(() => setText(value), [value])
  return (
    <input
      className="text-field"
      aria-label={label}
      value={text}
      placeholder={placeholder}
      spellCheck={false}
      onChange={(event) => setText(event.target.value)}
      onBlur={() => text !== value && onCommit(text)}
      onKeyDown={(event) => {
        if (event.key === 'Escape') setText(value)
        if (event.key === 'Enter' || event.key === 'Escape') event.currentTarget.blur()
      }}
    />
  )
}
