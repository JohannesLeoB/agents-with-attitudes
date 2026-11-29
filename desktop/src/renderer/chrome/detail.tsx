// What a card shows about one thing: its picture, statements, texts, citations and chips.
import type { ComponentProps, ReactNode } from 'react'
import { cx } from './basics'
import { BlockHead } from './fields'
import './detail.css'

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
