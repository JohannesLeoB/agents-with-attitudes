// Controls: choice pill with a menu, segmented control, text button and the card deck at a lane's foot.
import { useEffect, useRef, useState, type ReactNode } from 'react'
import { Glyph, Mark } from './marks'
import type { IconName } from './icons'

export interface Choice<T extends string> { id: T; label: string }

export function ChoiceButton<T extends string>({ value, choices, onChange, label }: {
  value: T; choices: Choice<T>[]; onChange: (id: T) => void; label?: string
}) {
  const [open, setOpen] = useState(false)
  const host = useRef<HTMLDivElement>(null)
  useEffect(() => {
    if (!open) return
    const close = (event: MouseEvent) => { if (!host.current?.contains(event.target as Node)) setOpen(false) }
    window.addEventListener('mousedown', close)
    return () => window.removeEventListener('mousedown', close)
  }, [open])
  const shown = label ?? choices.find((choice) => choice.id === value)?.label ?? ''
  return (
    <div className="choice-host" ref={host}>
      <button className="choice text-body" onClick={() => setOpen(!open)} aria-expanded={open}>
        <span className="truncate">{shown}</span>
        <Glyph name="chevron" size="small" />
      </button>
      {open ? (
        <div className="menu" role="menu">
          {choices.map((choice) => (
            <div key={choice.id} role="menuitemradio" aria-checked={choice.id === value} className={'menu-row text-body' + (choice.id === value ? ' checked' : '')}
              onClick={() => { onChange(choice.id); setOpen(false) }}>
              <span className="menu-check">{choice.id === value ? <Glyph name="check" size="small" /> : null}</span>
              {choice.label}
            </div>
          ))}
        </div>
      ) : null}
    </div>
  )
}

export function SegmentedControl<T extends string>({ value, choices, onChange }: {
  value: T; choices: Choice<T>[]; onChange: (id: T) => void
}) {
  return (
    <div className="segmented" role="radiogroup">
      {choices.map((choice) => (
        <button key={choice.id} role="radio" aria-checked={choice.id === value} className={'segment text-control' + (choice.id === value ? ' on' : '')}
          onClick={() => onChange(choice.id)}>{choice.label}</button>
      ))}
    </div>
  )
}

export function TextButton({ label, glyph, onClick, disabled }: { label: string; glyph?: IconName; onClick: () => void; disabled?: boolean }) {
  return (
    <button className="text-button text-body" onClick={onClick} disabled={disabled}>
      {glyph ? <Glyph name={glyph} size="small" /> : null}
      {label}
    </button>
  )
}

export interface DeckEntry { id: string; glyph: IconName; name: string; help?: string }

/** The stack at a lane's foot: the current entry on top, the others fan out above it on demand. */
export function CardDeck({ current, entries, onPick, help }: {
  current: DeckEntry; entries: DeckEntry[]; onPick: (id: string) => void; help: (open: boolean) => string
}) {
  const [open, setOpen] = useState(false)
  const others = entries.filter((entry) => entry.id !== current.id)
  return (
    <div className="deck">
      {open ? others.map((entry, index) => (
        <div key={entry.id} className="deck-card" style={{ '--stack': `var(--stack-${Math.min(index, 4)}-surface)`, '--stack-ink': `var(--stack-${Math.min(index, 4)}-ink)` } as React.CSSProperties}
          role="button" title={entry.help ?? entry.name} onClick={() => { onPick(entry.id); setOpen(false) }}>
          <Mark glyph={entry.glyph} />
          <span className="text-bodyEmphasis truncate">{entry.name}</span>
        </div>
      )) : null}
      <div className="deck-head">
        <Mark glyph={current.glyph} />
        <span className="text-bodyEmphasis truncate grow">{current.name}</span>
        <button className="symbol" title={help(open)} aria-label={help(open)} onClick={() => setOpen(!open)}>
          <StackGlyph open={open} />
        </button>
      </div>
    </div>
  )
}

function StackGlyph({ open }: { open: boolean }) {
  return (
    <svg className="glyph" viewBox="0 0 16 16" style={{ width: 'var(--size-icon)', height: 'var(--size-icon)' }} aria-hidden>
      <path d={open ? 'M2.5 4.5h11v9h-11ZM2.5 10.5h11' : 'M2.5 2.5h11v11h-11ZM2.5 10.5h11'} style={{ strokeWidth: 'var(--size-iconStroke)' }} />
    </svg>
  )
}

export function Scroll({ children, className = '' }: { children?: ReactNode; className?: string }) {
  return <div className={'lane-scroll ' + className}>{children}</div>
}
