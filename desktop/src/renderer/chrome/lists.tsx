// What lanes list: plain rows, rich rows and tiles, and the cards of the start page.
import { type DragEvent, Fragment, type KeyboardEvent, type MouseEvent, type ReactNode, useEffect, useRef, useState } from 'react'
import { cx, type Icon, Mark } from './basics'
import { SectionHead } from './fields'
import './lists.css'

// ======== lists ========

const onEnter = (run: (event: MouseEvent) => void) => (event: KeyboardEvent) => {
  if (event.key === 'Enter' && event.target === event.currentTarget) run(event as unknown as MouseEvent)
}

/** The sentinel at the end of a list that is pulled in pieces: it asks for more when it comes near the view. */
function Pull({ more }: { more: () => void }) {
  const mark = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const watch = new IntersectionObserver((seen) => seen[0]?.isIntersecting && more(), { rootMargin: '600px' })
    if (mark.current) watch.observe(mark.current)
    return () => watch.disconnect()
  }, [more])
  return <div ref={mark} className="pull-end" />
}

/**
 * A long list in pieces: the first `step` entries, then `step` more each time `end` (placed after the list) comes near the view.
 * `reset` names what the list is, its filter and order; another one starts from its first piece again.
 */
export function usePulled<T>(list: T[], reset: string, step = 120): { shown: T[]; end: ReactNode } {
  const [count, setCount] = useState(step)
  useEffect(() => setCount(step), [reset, step])
  const more = list.length > count
  return { shown: more ? list.slice(0, count) : list, end: more ? <Pull key={count} more={() => setCount((now) => now + step)} /> : null }
}

export type LaneRowProps = {
  icon?: Icon
  letters?: string
  label: string
  selected?: boolean
  count?: number
  /** The count asks for attention: shown in signal. */
  attention?: boolean
  /** Quiet text or controls at the row's end, e.g. a width. */
  trailing?: ReactNode
  onClick: (event: MouseEvent) => void
  onMenu?: (event: MouseEvent) => void
  onDrop?: (event: DragEvent) => void
}

/** A row of the left lane: mark (left out when there is neither icon nor letters), name, count. `selected` inverts it; Return acts like a click. `trailing` shows quiet text at the end, `attention` turns the count to signal. */
export const LaneRow = ({ icon, letters, label, selected, count, attention, trailing, onClick, onMenu, onDrop }: LaneRowProps) => (
  <div
    className={cx('lane-row', selected && 'selected')}
    role="button"
    tabIndex={0}
    aria-current={selected}
    onClick={onClick}
    onContextMenu={onMenu}
    onKeyDown={onEnter(onClick)}
    onDragOver={onDrop && ((event) => event.preventDefault())}
    onDrop={onDrop}
  >
    {(icon || letters) && <Mark icon={icon} letters={letters} />}
    <span className="label">{label}</span>
    {trailing !== undefined && <span className="trailing">{trailing}</span>}
    {!!count && <span className={cx('counter', attention && 'signal')}>{count}</span>}
  </div>
)

export type Facet = Omit<LaneRowProps, 'onClick'> & {
  id: string
  /** Acts instead of choosing the entry, e.g. a menu on the bin. */
  onClick?: (event: MouseEvent) => void
}
export type FacetGroup = { id: string; heading?: ReactNode; facets: Facet[] }

/** The facets of a left lane: groups with an optional heading, each entry a row with its count and its selection. The area passes its data; `onPick` hears which entry (and group) was chosen. */
export const FacetList = ({ groups, onPick }: { groups: FacetGroup[]; onPick: (id: string, group: string) => void }) => (
  <>
    {groups.map((group) => (
      <Fragment key={group.id}>
        {group.heading !== undefined && <SectionHead>{group.heading}</SectionHead>}
        {group.facets.map(({ id, onClick, ...row }) => (
          <LaneRow key={id} {...row} onClick={onClick ?? (() => onPick(id, group.id))} />
        ))}
      </Fragment>
    ))}
  </>
)

export type RichRowProps = {
  mark: ReactNode
  title: ReactNode
  meta?: ReactNode
  lines?: ReactNode[]
  actions?: ReactNode
  selected?: boolean
  /** Text handed over when the row is dragged. */
  drag?: string
  onClick: (event: MouseEvent) => void
  onMenu?: (event: MouseEvent) => void
}

/** A rich row of the middle lane: mark, title, meta, up to two lines below. `actions` replace the meta on hover; `drag` hands a text over when dragged. */
export const RichRow = ({ mark, title, meta, lines = [], actions, selected, drag, onClick, onMenu }: RichRowProps) => (
  <div
    className={cx('rich-row', selected && 'selected', !!actions && 'with-actions')}
    role="button"
    tabIndex={0}
    aria-current={selected}
    draggable={!!drag}
    onDragStart={drag ? (event) => event.dataTransfer.setData('text/plain', drag) : undefined}
    onClick={onClick}
    onContextMenu={onMenu}
    onKeyDown={onEnter(onClick)}
  >
    {mark}
    <div className="rich-body">
      <div className="rich-head">
        <span className="rich-title">{title}</span>
        <span className="rich-meta">{meta}</span>
      </div>
      {lines
        .filter((line) => line !== undefined && line !== '')
        .map((line, index) => (
          <div key={index} className="rich-line">
            {line}
          </div>
        ))}
    </div>
    {actions && <div className="row-actions">{actions}</div>}
  </div>
)

/** The line of a rich row that carries what the thing is about (a subject); `strong` for what is new. */
export const RichEmphasis = ({ children, strong }: { children: ReactNode; strong?: boolean }) => <span className={cx('rich-emphasis', strong && 'strong')}>{children}</span>

export type IdRowProps = {
  /** The identifier in the fixed first column, e.g. ATM-BRD-0001. */
  id: string
  title: ReactNode
  /** Chips under the title, e.g. a `Chip` each for domain, status and evidence. */
  chips?: ReactNode
  selected?: boolean
  onClick: (event: MouseEvent) => void
  onMenu?: (event: MouseEvent) => void
}

/** A row of the middle lane that is found by its identifier: a quiet id column of fixed width, the title that wraps, and chips under it. `selected` inverts the row and its chips; Return acts like a click. */
export const IdRow = ({ id, title, chips, selected, onClick, onMenu }: IdRowProps) => (
  <div
    className={cx('id-row', selected && 'selected')}
    role="button"
    tabIndex={0}
    aria-current={selected}
    onClick={onClick}
    onContextMenu={onMenu}
    onKeyDown={onEnter(onClick)}
  >
    <span className="id-column">{id}</span>
    <span className="id-body">
      <span className="id-title">{title}</span>
      {chips && <span className="id-chips">{chips}</span>}
    </span>
  </div>
)

export type TileEntry = {
  id: string
  mark: ReactNode
  title: string
  meta?: ReactNode
  text?: ReactNode
  add?: boolean
  current?: boolean
  onClick: () => void
  onMenu?: (event: MouseEvent) => void
}

/** Tiles in a grid that fills the lane; an `add` tile invites a new entry. */
export const Tiles = ({ entries, end }: { entries: TileEntry[]; end?: ReactNode }) => (
  <div className="tiles">
    {entries.map((entry) => (
      <button
        key={entry.id}
        className={cx('tile', entry.add && 'add', entry.current && 'current')}
        onClick={entry.onClick}
        onContextMenu={entry.onMenu}
      >
        <span className="tile-head">
          {entry.mark}
          <span>
            <b>{entry.title}</b>
            {entry.meta && <small>{entry.meta}</small>}
          </span>
        </span>
        {entry.text && <span className="tile-text">{entry.text}</span>}
      </button>
    ))}
    {end}
  </div>
)

// ======== The start page ========

// The start page: cards side by side, each reporting for one area.

/** The cards of the start page side by side, as many to a row as fit. */
export const CardGrid = ({ children }: { children: ReactNode }) => <div className="card-grid">{children}</div>

/** A card of the start page: its head opens the area the card reports for and shows how many entries wait there; below come the entries, or a quiet note (`empty`) when there are none. */
export const SummaryCard = ({ title, count, empty, onOpen, children }: { title: string; count: number; empty?: string; onOpen: () => void; children?: ReactNode }) => (
  <section className="summary-card" aria-label={title}>
    <button className="summary-head" onClick={onOpen}>
      <b>{title}</b>
      <span className="counter">{count || ''}</span>
    </button>
    {empty !== undefined && <p className="muted summary-empty">{empty}</p>}
    {children}
  </section>
)
