// What lives inside a lane: the head with title and tools, rows, section heads and form rows.
import type { ReactNode } from 'react'
import { Counter, Mark } from './marks'
import type { IconName } from './icons'

export function LaneHead({ title, detail, count, tools }: { title?: string; detail?: string; count?: string | number; tools?: ReactNode }) {
  return (
    <header className="lane-head">
      {title !== undefined ? (
        <div className="head-title" title={title}>
          <div className="head-title-text">
            <span className="text-bodyEmphasis truncate-middle">{title}</span>
            {detail ? <span className="text-caption tone-tertiary truncate">{detail}</span> : null}
          </div>
          {count !== undefined ? <Counter value={count} /> : null}
        </div>
      ) : null}
      <span className="grow" />
      <div className="head-tools">{tools}</div>
    </header>
  )
}

export function LaneRow({ glyph, letters, label, selected = false, count, attention = false, onClick, trailing }: {
  glyph?: IconName; letters?: string; label: string; selected?: boolean; count?: string | number; attention?: boolean
  onClick?: () => void; trailing?: ReactNode
}) {
  return (
    <div className={'lane-row' + (selected ? ' selected' : '')} role="button" aria-pressed={selected} title={label} onClick={onClick}>
      {glyph || letters ? <Mark glyph={glyph} letters={letters} inverted={selected} /> : null}
      <span className={(selected ? 'text-bodyEmphasis' : 'text-body') + ' row-label truncate'}>{label}</span>
      {count !== undefined || trailing ? (
        <span className="row-trailing">
          {count !== undefined ? <Counter value={count} tone={selected ? 'onInverse' : attention ? 'signal' : undefined} /> : null}
          {trailing}
        </span>
      ) : null}
    </div>
  )
}

export function SectionHead({ label, value, open, onToggle }: { label: string; value?: ReactNode; open?: boolean; onToggle?: () => void }) {
  return (
    <div className={'section-head' + (onToggle ? ' foldable' : '')} onClick={onToggle}>
      <span className="text-caption tone-tertiary grow truncate">{label}</span>
      {value !== undefined ? <span className="text-caption tone-tertiary">{value}</span> : null}
      {onToggle ? <span className={'fold-chevron' + (open ? ' open' : '')}><ChevronSmall /></span> : null}
    </div>
  )
}

export function FieldRow({ label, children, last = false }: { label: string; children: ReactNode; last?: boolean }) {
  return (
    <div className={'field-row' + (last ? ' last' : '')}>
      <span className="text-body field-label">{label}</span>
      <span className="field-value">{children}</span>
    </div>
  )
}

export function Fold({ label, value, open = true, onToggle, children }: {
  label: string; value?: ReactNode; open?: boolean; onToggle?: () => void; children: ReactNode
}) {
  return (
    <section className="fold">
      <SectionHead label={label} value={value} open={open} onToggle={onToggle} />
      {open ? <div className="fold-body">{children}</div> : null}
    </section>
  )
}

export function Hint({ children }: { children: ReactNode }) {
  return <p className="hint text-body tone-secondary">{children}</p>
}

function ChevronSmall() {
  return (
    <svg className="glyph" viewBox="0 0 16 16" style={{ width: 'var(--size-iconSmall)', height: 'var(--size-iconSmall)' }} aria-hidden>
      <path d="M4 6l4 4 4-4" style={{ strokeWidth: 'var(--size-iconSmallStroke)' }} />
    </svg>
  )
}
