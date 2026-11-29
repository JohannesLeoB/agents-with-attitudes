// A sortable table with tick boxes; rows drag their id.
import type { MouseEvent, ReactNode } from 'react'
import { t } from '../core/texts'
import { cx, Glyph } from './basics'
import './table.css'

export type Column = { id: string; title: string; numeric?: boolean; alert?: boolean }
export type TableRow = { id: string; cells: ReactNode[]; current?: boolean; marked?: boolean; signal?: boolean }

type Props = {
  columns: Column[]
  rows: TableRow[]
  sort: { field: string; down: boolean }
  onSort: (field: string) => void
  open: (id: string) => void
  mark: (id: string) => void
  markAll: () => void
  menu?: (id: string, event: MouseEvent) => void
  /** Placed after the rows: the end of a list that is pulled in pieces. */
  end?: ReactNode
}

const Box = ({ on, label, onClick }: { on: boolean; label: string; onClick: () => void }) => (
  <button
    role="checkbox"
    aria-checked={on}
    aria-label={label}
    className={cx('box', on && 'on')}
    onClick={(event) => {
      event.stopPropagation()
      onClick()
    }}
  >
    {on && <Glyph icon="check" small />}
  </button>
)

/** Click opens, ⌘-click or space marks, Return opens. */
export function Table({ columns, rows, sort, onSort, open, mark, markAll, menu, end }: Props) {
  const all = rows.length > 0 && rows.every((row) => row.marked)
  return (
    <div className="table-wrap">
      <table>
        <thead>
          <tr>
            <th className="tick">
              <Box on={all} label={t('chrome.table.markAll')} onClick={markAll} />
            </th>
            {columns.map((column) => (
              <th key={column.id} className={cx(column.numeric && 'numeric')}>
                <button onClick={() => onSort(column.id)}>
                  {column.title}
                  {sort.field === column.id && <span>{sort.down ? ' ↓' : ' ↑'}</span>}
                </button>
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr
              key={row.id}
              className={cx(row.current && 'current', row.signal && 'signal')}
              tabIndex={0}
              draggable
              onDragStart={(event) => event.dataTransfer.setData('text/plain', row.id)}
              onClick={(event) => (event.metaKey ? mark(row.id) : open(row.id))}
              onKeyDown={(event) => {
                if (event.key === 'Enter') open(row.id)
                if (event.key === ' ') {
                  event.preventDefault()
                  mark(row.id)
                }
              }}
              onContextMenu={(event) => menu?.(row.id, event)}
            >
              <td className="tick">
                <Box on={!!row.marked} label={t('chrome.table.mark')} onClick={() => mark(row.id)} />
              </td>
              {row.cells.map((cell, index) => (
                <td
                  key={columns[index].id}
                  className={cx(columns[index].numeric && 'numeric', row.signal && columns[index].alert && 'alert')}
                >
                  {cell}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
      {end}
    </div>
  )
}
