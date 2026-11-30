// A column of the window: the lane, its folded rail, and the stack of opened cards on the right; what a card shows about one thing (picture, statements, texts, citations, chips);
// and the deck at a lane's foot: the current entry on top, the others fan out above it on demand.
import { type ComponentProps, type CSSProperties, type MouseEvent, type ReactNode, useState } from 'react'
import { t } from '../core/texts'
import { cx, type Icon, Mark, SymbolButton } from './basics'
import { BlockHead } from './fields'
import './lane.css'
import { type MenuEntry, showMenu } from './menu'

// ======== lane ========

export type RailMark = { id: string; icon: Icon; help: string; on?: boolean; run: () => void }

export type LaneProps = {
  name: string
  title?: ReactNode
  /** A second, quieter line under the title. */
  detail?: ReactNode
  count?: number
  /** Replaces the title when the lane's head is something else, e.g. a search field or the front card. */
  head?: ReactNode
  tools?: ReactNode
  foot?: ReactNode
  children: ReactNode
  onFold?: () => void
}

/** One column of the window: head with title, optional detail and count, tools on the right; scrolling body; optional foot. With `onFold` the fold button appears. */
export function Lane({ name, title, detail, count, head, tools, foot, children, onFold }: LaneProps) {
  const [scrolled, setScrolled] = useState(false)
  return (
    <section className="lane" aria-label={name}>
      <header className={cx('lane-head', scrolled && 'scrolled')}>
        {head ??
          (title !== undefined &&
            (detail !== undefined ? (
              <div className="stack-title">
                <div>
                  <b>{title}</b>
                  <small>{detail}</small>
                </div>
                {!!count && <span className="counter">{count}</span>}
              </div>
            ) : (
              <h2>
                <span>{title}</span>
                {!!count && <span className="counter">{count}</span>}
              </h2>
            )))}
        <span className="spacer" />
        {tools}
        {onFold && <SymbolButton icon="minus" help={t('chrome.lane.fold.named', name)} onClick={onFold} />}
      </header>
      <div className="lane-scroll" onScroll={(event) => setScrolled(event.currentTarget.scrollTop > 0)}>
        {children}
      </div>
      {foot && <footer className="lane-foot">{foot}</footer>}
    </section>
  )
}

/** A lane head that is a button: the title and a chevron; it opens the menu that switches what the lane shows. */
export const LaneSwitch = ({ title, onClick }: { title: string; onClick: (event: MouseEvent) => void }) => (
  <button className="lane-switch" onClick={onClick}>
    <h2>
      <span>{title}</span>
    </h2>
    <span aria-hidden="true">⌄</span>
  </button>
)

/** A word in the foot of a lane, taking what room the buttons beside it leave. */
export const FootLabel = ({ children }: { children: ReactNode }) => <b className="foot-label">{children}</b>

/** The one big action of a lane foot: a mark, what it does, and a quiet note beside it. */
export const FootAction = ({ icon, label, note, onClick }: { icon: Icon; label: string; note?: string; onClick: () => void }) => (
  <button className="foot-action" onClick={onClick}>
    <Mark icon={icon} />
    <b>{label}</b>
    <span>{note}</span>
  </button>
)

/** A folded lane: the unfold button, then its marks. */
export const Rail = ({ name, marks, onOpen }: { name: string; marks: RailMark[]; onOpen: () => void }) => (
  <section className="lane rail" aria-label={name}>
    <SymbolButton icon="chevron" help={t('chrome.lane.unfold.named', name)} onClick={onOpen} />
    {marks.map((mark) => (
      <SymbolButton key={mark.id} icon={mark.icon} help={mark.help} on={mark.on} onClick={mark.run} />
    ))}
  </section>
)

export type StackCard = {
  id: string
  mark: ReactNode
  title: string
  meta?: ReactNode
  /** Commands of the card that belong in the lane's head, e.g. connect; they sit before the more menu and the close button. */
  tools?: ReactNode
  menu?: MenuEntry[]
  foot?: ReactNode
  body: ReactNode
}

type StackProps = {
  name: string
  cards: StackCard[]
  empty: string
  bring: (id: string) => void
  close: (id: string) => void
  onFold: () => void
}

/**
 * The right lane: opened things stack up, the front one gives its head to the lane,
 * the others stay visible as tabs. One head line, no name twice.
 */
export function StackLane({ name, cards, empty, bring, close, onFold }: StackProps) {
  const front = cards[cards.length - 1]
  const behind = cards.slice(0, -1)
  if (!front)
    return (
      <Lane name={name} title={name} onFold={onFold}>
        <div className="placeholder">
          <p>{empty}</p>
        </div>
      </Lane>
    )
  return (
    <Lane
      name={name}
      onFold={onFold}
      head={
        <div className="stack-title">
          {front.mark}
          <div>
            <b title={front.title}>{front.title}</b>
            {front.meta && <small>{front.meta}</small>}
          </div>
        </div>
      }
      tools={
        <>
          {front.tools}
          {front.menu && <SymbolButton icon="more" help={t('chrome.lane.more')} onClick={(event) => showMenu(event, front.menu!)} />}
          <SymbolButton icon="close" help={t('chrome.close')} onClick={() => close(front.id)} />
        </>
      }
      foot={front.foot}
    >
      {behind.length > 0 && (
        <div className="stack-tabs">
          {behind.map((card, index) => (
            <div
              key={card.id}
              className="stack-tab"
              role="button"
              tabIndex={0}
              style={{ background: `var(--stack-${Math.min(behind.length - 1 - index, 4)}-surface)` }}
              onClick={() => bring(card.id)}
              onKeyDown={(event) => event.key === 'Enter' && bring(card.id)}
            >
              {card.mark}
              <b>{card.title}</b>
              <SymbolButton icon="close" help={t('chrome.close')} bare onClick={() => close(card.id)} />
            </div>
          ))}
        </div>
      )}
      <div key={front.id} className="stack-body">
        {front.body}
      </div>
    </Lane>
  )
}

// ======== What a card shows ========

// What a card shows about one thing: its picture, statements, texts, citations and chips.

/** The picture of a thing, as wide as the card, never taller than a tile. */
export const Picture = (props: Omit<ComponentProps<'img'>, 'className' | 'alt'>) => <img className="photo" alt="" {...props} />

/** The body of a detail card: its parts one under the other. */
export const DetailBody = ({ children }: { children: ReactNode }) => <div className="detail-body">{children}</div>

/** The main statement of a detail, with quiet ones under it. */
export const Statements = ({ children }: { children: ReactNode }) => <div className="statements">{children}</div>

/** A quiet small text; `code` is for identifiers. */
export const Quiet = ({ children, code }: { children: ReactNode; code?: boolean }) => <span className={cx('quiet', code && 'code')}>{children}</span>

/** A longer text under its own head; `code` sets it in the code face. Empty text shows nothing. */
export const TextBlock = ({ name, children, code }: { name: string; children?: string; code?: boolean }) =>
  children ? (
    <>
      <BlockHead>{name}</BlockHead>
      <p className={cx('text-block', code && 'code')}>{children}</p>
    </>
  ) : null

/** A cited thing: a title and quiet lines under it, set in from the card edge. */
export const Citation = ({ title, children }: { title?: ReactNode; children?: ReactNode }) => (
  <div className="citation">
    {title !== undefined && <span className="citation-title">{title}</span>}
    {children}
  </div>
)

/** Chips side by side. `inset` sets them in from the card edge and lets them wrap. */
export const ChipRow = ({ children, inset }: { children: ReactNode; inset?: boolean }) => <span className={cx('chip-row', inset && 'inset')}>{children}</span>

// ======== The deck at a lane's foot ========

// The deck at a lane's foot: the current entry on top, the others fan out above it on demand.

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
