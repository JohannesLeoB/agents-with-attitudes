// Columns of cards; dragging a card into another column calls `move`.
import { type ReactNode, useState } from 'react'
import { cx } from './basics'
import './board.css'

export type BoardColumn = {
  id: string
  title: string
  meta?: ReactNode
  cards: { id: string; body: ReactNode; open: () => void }[]
}

/** Columns of cards; dragging a card into another column calls `move`. */
export function Board({
  columns,
  move,
  current,
}: {
  columns: BoardColumn[]
  move: (card: string, column: string) => void
  current?: string
}) {
  const [over, setOver] = useState<string | null>(null)
  return (
    <div className="board">
      {columns.map((column) => (
        <section
          key={column.id}
          className={cx('board-column', over === column.id && 'over')}
          aria-label={column.title}
          onDragOver={(event) => {
            event.preventDefault()
            setOver(column.id)
          }}
          onDragLeave={(event) => !event.currentTarget.contains(event.relatedTarget as Node) && setOver(null)}
          onDrop={(event) => {
            event.preventDefault()
            setOver(null)
            move(event.dataTransfer.getData('text/plain'), column.id)
          }}
        >
          <header>
            <b>{column.title}</b>
            <span className="counter">{column.cards.length || ''}</span>
            {column.meta && <small>{column.meta}</small>}
          </header>
          {column.cards.map((card) => (
            <div
              key={card.id}
              className={cx('board-card', current === card.id && 'current')}
              role="button"
              tabIndex={0}
              draggable
              onDragStart={(event) => event.dataTransfer.setData('text/plain', card.id)}
              onClick={card.open}
              onKeyDown={(event) => event.key === 'Enter' && card.open()}
            >
              {card.body}
            </div>
          ))}
        </section>
      ))}
    </div>
  )
}
