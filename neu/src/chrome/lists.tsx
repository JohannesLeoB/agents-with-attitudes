import { MouseEvent, ReactNode } from "react";
import { Icon, Mark } from "./basics";

type LaneRowProps = { icon?: Icon; letters?: string; label: string; selected?: boolean; count?: number; onClick: () => void; onMenu?: (e: MouseEvent) => void };

export const LaneRow = ({ icon, letters, label, selected, count, onClick, onMenu }: LaneRowProps) =>
  <div className={selected ? "lane-row selected" : "lane-row"} role="button" tabIndex={0} onClick={onClick} onContextMenu={onMenu}
       onKeyDown={e => e.key === "Enter" && onClick()}>
    <Mark icon={icon} letters={letters} />
    <span className="label">{label}</span>
    {!!count && <span className="counter">{count}</span>}
  </div>;

type RichProps = {
  mark: ReactNode; title: ReactNode; meta?: ReactNode; lines: ReactNode[]; actions?: ReactNode; selected?: boolean; unread?: boolean;
  onClick: (e: MouseEvent) => void; onMenu?: (e: MouseEvent) => void;
};

export const RichRow = ({ mark, title, meta, lines, actions, selected, unread, onClick, onMenu }: RichProps) =>
  <div className={["rich-row", selected && "selected", unread && "unread"].filter(Boolean).join(" ")} role="button" tabIndex={0}
       onClick={onClick} onContextMenu={onMenu} onKeyDown={e => e.key === "Enter" && onClick(e as unknown as MouseEvent)}>
    {mark}
    <div className="rich-body">
      <div className="rich-head"><span className="rich-title">{title}</span><span className="rich-meta">{meta}</span></div>
      {lines.map((line, i) => <div key={i} className="rich-line">{line}</div>)}
    </div>
    {actions && <div className="row-actions">{actions}</div>}
  </div>;

export type TileEntry = { id: string; mark: ReactNode; title: string; meta?: string; text?: string; add?: boolean; current?: boolean; onClick: () => void };

export const Tiles = ({ entries }: { entries: TileEntry[] }) =>
  <div className="tiles">
    {entries.map(e =>
      <button key={e.id} className={["tile", e.add && "add", e.current && "current"].filter(Boolean).join(" ")} onClick={e.onClick}>
        <span className="tile-head">{e.mark}<span><b>{e.title}</b>{e.meta && <small>{e.meta}</small>}</span></span>
        {e.text && <span className="tile-text">{e.text}</span>}
      </button>)}
  </div>;

export type StackCard = { id: string; mark: ReactNode; title: string; meta?: string; tools?: ReactNode; close: () => void; bring: () => void; body: ReactNode };

export function CardStack({ cards }: { cards: StackCard[] }) {
  return (
    <div className="stack">
      {cards.map((card, i) => {
        const depth = cards.length - 1 - i;
        const level = depth === 0 ? "" : `var(--stack-${Math.min(depth, 5) - 1}-surface)`;
        return (
          <article key={card.id} className={depth === 0 ? "card front" : "card"} style={{ top: 4 + i * 44, background: level || undefined }}
                   onClick={() => depth > 0 && card.bring()}>
            <header>
              {card.mark}
              <b>{card.title}</b>
              <span className="card-meta">{card.meta}</span>
              {card.tools}
              <button className="card-close" title="Schließen" aria-label="Schließen" onClick={e => { e.stopPropagation(); card.close(); }}>
                <svg className="glyph" viewBox="0 0 16 16"><path d="M4.5 4.5l7 7M11.5 4.5l-7 7" /></svg>
              </button>
            </header>
            {depth === 0 && <div className="card-body">{card.body}</div>}
          </article>
        );
      })}
    </div>
  );
}
