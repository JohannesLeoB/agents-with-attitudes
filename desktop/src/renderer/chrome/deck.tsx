// The deck at a lane's foot: the current entry on top, the others fan out above it on demand.
import { type CSSProperties, useState } from 'react'
import { type Icon, Mark } from './basics'
import './deck.css'

export type DeckEntry = { id: string; icon: Icon; name: string; help?: string }

/** The deck at a lane's foot: the current entry on top; the others fan out above it on demand, like cards. */
export function CardDeck({ current, entries, onPick, help }: {
  current: DeckEntry
  entries: DeckEntry[]
  onPick: (id: string) => void
  /** The toggle's text, for open and closed. */
  help: (open: boolean) => string
}) {
  const [open, setOpen] = useState(false)
  const others = entries.filter((entry) => entry.id !== current.id)
  return (
    <div className="deck">
      {open &&
        others.map((entry, index) => {
          const depth = Math.min(index, 4)
          const style = { '--deck-surface': `var(--stack-${depth}-surface)`, '--deck-ink': `var(--stack-${depth}-ink)` } as CSSProperties
          return (
            <div
              key={entry.id}
              className="deck-card"
              style={style}
              role="button"
              tabIndex={0}
              title={entry.help ?? entry.name}
              onClick={() => {
                onPick(entry.id)
                setOpen(false)
              }}
              onKeyDown={(event) => {
                if (event.key !== 'Enter') return
                onPick(entry.id)
                setOpen(false)
              }}
            >
              <Mark icon={entry.icon} />
              <b>{entry.name}</b>
            </div>
          )
        })}
      <div className="deck-head">
        <Mark icon={current.icon} />
        <b>{current.name}</b>
        <button className="symbol" title={help(open)} aria-label={help(open)} aria-expanded={open} onClick={() => setOpen(!open)}>
          <svg className="glyph" viewBox="0 0 16 16" aria-hidden="true">
            <path d={open ? 'M2.5 4.5h11v9h-11ZM2.5 10.5h11' : 'M2.5 2.5h11v11h-11ZM2.5 10.5h11'} />
          </svg>
        </button>
      </div>
    </div>
  )
}
