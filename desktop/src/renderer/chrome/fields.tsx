// Settings rows and their controls: value field, toggle, segments, choice, add row, block heads.
import { readNumber } from '../../shared/basics'
import { type ReactNode, useEffect, useRef, useState } from 'react'
import { locale, t } from '../core/texts'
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
  type?: 'text' | 'date' | 'number' | 'password'
  wide?: boolean
  /** One line only: for values that become a file or folder name. */
  single?: boolean
  onChange: (value: string) => void
}

/**
 * Commits when leaving the field or on Return; Escape puts the shown value back and writes nothing.
 * Text keeps its line breaks: it edits in a textarea that grows with its lines (Shift+Return starts a new line).
 */
export function ValueField({ value, prompt, label, type = 'text', wide, single, onChange }: ValueFieldProps) {
  const cancelled = useRef(false)
  const area = useRef<HTMLTextAreaElement>(null)
  const grow = () => {
    const box = area.current
    if (!box) return
    box.style.height = 'auto'
    box.style.height = `${box.scrollHeight}px`
  }
  useEffect(grow, [value])
  const common = {
    className: cx('value-field', wide && 'wide', !value && 'empty'),
    defaultValue: value,
    placeholder: prompt,
    'aria-label': label ?? prompt,
    spellCheck: type === 'text',
  }
  const leave = (field: HTMLInputElement | HTMLTextAreaElement) => {
    if (cancelled.current) field.value = value
    else {
      // A value that becomes a file or folder name stays one line, also when pasted over line breaks.
      const typed = single ? field.value.replace(/\s*\n\s*/g, ' ').trim() : field.value
      if (typed !== value) onChange(typed)
    }
    cancelled.current = false
  }
  if (type !== 'text')
    return (
      <input
        {...common}
        key={value}
        type={type}
        onKeyDown={(event) => {
          if (event.key === 'Escape') cancelled.current = true
          if (event.key === 'Enter' || event.key === 'Escape') event.currentTarget.blur()
        }}
        onBlur={(event) => leave(event.target)}
      />
    )
  return (
    <textarea
      {...common}
      key={value}
      ref={area}
      rows={1}
      onInput={grow}
      onFocus={grow}
      onKeyDown={(event) => {
        if (event.key === 'Escape') cancelled.current = true
        if (event.key === 'Escape' || (event.key === 'Enter' && (single || !event.shiftKey))) {
          event.preventDefault()
          event.currentTarget.blur()
        }
      }}
      onBlur={(event) => leave(event.target)}
    />
  )
}

/** A secret typed in: masked, taken on Return or when the field is left, and emptied at once; what is stored is never shown again, only that something is (`stored`). */
export function SecretField({ stored, prompt, label, onCommit }: { stored: boolean; prompt: string; label: string; onCommit: (value: string) => void }) {
  return (
    <input
      className="value-field"
      type="password"
      autoComplete="off"
      spellCheck={false}
      placeholder={stored ? '••••••••' : prompt}
      aria-label={label}
      onKeyDown={(event) => event.key === 'Enter' && event.currentTarget.blur()}
      onBlur={(event) => {
        const typed = event.target.value.trim()
        event.target.value = ''
        if (typed) onCommit(typed)
      }}
    />
  )
}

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

export type BookField = { value: string; placeholder: string; label: string; decimal?: boolean; onChange: (value: string) => void }

/** A row to book something: a short field first (an amount), then what it is for, and the button; Return books. */
export function BookRow({ lead, text, action, enabled, onBook }: { lead: BookField; text: BookField; action: string; enabled: boolean; onBook: () => void }) {
  const field = (f: BookField, className?: string) => (
    <input
      className={className}
      inputMode={f.decimal ? 'decimal' : undefined}
      placeholder={f.placeholder}
      aria-label={f.label}
      value={f.value}
      onChange={(event) => f.onChange(event.target.value)}
    />
  )
  return (
    <div className="add-row" onKeyDown={(event) => event.key === 'Enter' && onBook()}>
      {field(lead, 'lead')}
      {field(text)}
      <TextButton disabled={!enabled} onClick={onBook}>
        {action}
      </TextButton>
    </div>
  )
}

/** Fields one under the other, close together. */
export const FieldStack = ({ children }: { children: ReactNode }) => <div className="field-stack">{children}</div>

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

const marks = new Intl.NumberFormat(locale).formatToParts(11111.1)
const group = marks.find((p) => p.type === 'group')?.value ?? ''
const decimal = marks.find((p) => p.type === 'decimal')?.value ?? '.'
const written = new Intl.NumberFormat(locale, { useGrouping: false, maximumFractionDigits: 20 })

/**
 * A number with its unit, right-aligned. Return or leaving commits, Escape restores; numbers are read in the app's language.
 * Something that is not a number, or lies outside `min`..`max` (`above`: strictly above it, for "any value over 0"), is not committed: the shown value comes back.
 * Emptying the field commits `undefined`, the call to take the inherited value over; the field then shows `value` again.
 */
export function NumberField({ value, placeholder, unit, label, min, above, max, onCommit }: {
  value: number | undefined
  placeholder?: number | string
  unit?: string
  label: string
  min?: number
  above?: number
  max?: number
  onCommit: (value: number | undefined) => void
}) {
  const shown = value === undefined ? '' : written.format(value)
  const [text, setText] = useState(shown)
  const picked = useRef(false)
  const cancelled = useRef(false)
  useEffect(() => setText(shown), [shown])
  const commit = () => {
    if (cancelled.current) {
      cancelled.current = false
      return setText(shown)
    }
    if (text === shown) return
    const parsed = text.trim() === '' ? undefined : (readNumber(text, { kind: 'locale', group, decimal }) ?? NaN)
    const valid = parsed === undefined || (Number.isFinite(parsed) && (min === undefined || parsed >= min) && (above === undefined || parsed > above) && (max === undefined || parsed <= max))
    if (!valid) return setText(shown)
    if (parsed !== value) onCommit(parsed)
    if (parsed === undefined) setText(shown)
  }
  return (
    <span className="number-field">
      <input
        inputMode="numeric"
        spellCheck={false}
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
          if (event.key === 'Escape') cancelled.current = true
          if (event.key === 'Enter' || event.key === 'Escape') event.currentTarget.blur()
        }}
      />
      {unit && <small>{unit}</small>}
    </span>
  )
}

/**
 * Minus, value, plus for a count. The value never leaves `min`..`max`; at either end the matching button rests.
 * For assistive technology it is one spin button: arrow keys step, Home and End jump to the ends, `unit` joins the spoken value.
 */
export function Stepper({ value, min = 0, max = Number.MAX_SAFE_INTEGER, label, unit, onChange }: {
  value: number
  min?: number
  max?: number
  /** Accessible name of the count, e.g. "Shelves". */
  label: string
  /** What is counted, spoken after the number, e.g. "shelves". */
  unit?: string
  onChange: (value: number) => void
}) {
  const go = (next: number) => {
    const to = Math.min(Math.max(next, min), max)
    if (to !== value) onChange(to)
  }
  const bounded = max < Number.MAX_SAFE_INTEGER
  return (
    <span
      className="stepper"
      role="spinbutton"
      tabIndex={0}
      aria-label={label}
      aria-valuenow={value}
      aria-valuemin={min}
      aria-valuemax={bounded ? max : undefined}
      aria-valuetext={unit ? `${value} ${unit}` : undefined}
      onKeyDown={(event) => {
        const next = { ArrowUp: value + 1, ArrowRight: value + 1, ArrowDown: value - 1, ArrowLeft: value - 1, Home: min, End: bounded ? max : undefined }[event.key]
        if (next === undefined) return
        event.preventDefault()
        go(next)
      }}
    >
      <SymbolButton icon="minus" help={t('chrome.count.less')} aria-hidden tabIndex={-1} disabled={value <= min} onClick={() => go(value - 1)} />
      <span className="stepper-value" aria-hidden>{value}</span>
      <SymbolButton icon="plus" help={t('chrome.count.more')} aria-hidden tabIndex={-1} disabled={value >= max} onClick={() => go(value + 1)} />
    </span>
  )
}

/** A line of text edited in place; Return or leaving commits, Escape restores. */
export function TextField({ value, label, placeholder, onCommit }: { value: string; label: string; placeholder?: string; onCommit: (value: string) => void }) {
  const [text, setText] = useState(value)
  const cancelled = useRef(false)
  useEffect(() => setText(value), [value])
  return (
    <input
      className="text-field"
      aria-label={label}
      value={text}
      placeholder={placeholder}
      spellCheck
      onChange={(event) => setText(event.target.value)}
      onBlur={() => {
        if (cancelled.current) setText(value)
        else if (text !== value) onCommit(text)
        cancelled.current = false
      }}
      onKeyDown={(event) => {
        if (event.key === 'Escape') cancelled.current = true
        if (event.key === 'Enter' || event.key === 'Escape') event.currentTarget.blur()
      }}
    />
  )
}
