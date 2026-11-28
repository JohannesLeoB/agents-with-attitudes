// Settings rows and their controls: value field, toggle, segments, choice, add row, block heads.
import { type ReactNode, useState } from 'react'
import { t } from '../core/texts'
import { cx, Glyph, TextButton } from './basics'
import { showMenu } from './menu'
import './fields.css'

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

export const ValueText = ({ children }: { children: ReactNode }) => <span className="value-text">{children}</span>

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
}: {
  options: [T, string][]
  value: T
  onChange: (value: T) => void
  label?: string
}) {
  const shown = options.find(([id]) => id === value)?.[1] ?? value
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

export const BlockHead = ({ children }: { children: ReactNode }) => <h4 className="block-head">{children}</h4>
export const BlockNote = ({ children }: { children: ReactNode }) => <p className="block-note">{children}</p>
export const Buttons = ({ children }: { children: ReactNode }) => <div className="buttons">{children}</div>

export const SectionHead = ({ children, note }: { children: ReactNode; note?: ReactNode }) => (
  <div className="section-head">
    <span>{children}</span>
    {note && <span>{note}</span>}
  </div>
)
