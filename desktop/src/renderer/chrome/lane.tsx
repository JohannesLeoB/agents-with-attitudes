// A column of the window: the lane, its folded rail, and the stack of opened cards on the right.
import { type MouseEvent, type ReactNode, useState } from 'react'
import { t } from '../core/texts'
import { cx, type Icon, Mark, SymbolButton } from './basics'
import { type MenuEntry, showMenu } from './menu'
import './lane.css'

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
