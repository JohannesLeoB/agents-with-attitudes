// The start page: cards side by side, each reporting for one area.
import type { ReactNode } from 'react'
import './start.css'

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
