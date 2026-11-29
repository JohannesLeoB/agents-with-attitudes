// The short note after a gesture, with an optional way back.
import type { ReactNode } from 'react'
import './toast.css'

/** The short note after a gesture, at the bottom centre, with an optional way back (`action`). */
export const Toast = ({ text, count = 1, action, onAction }: { text: ReactNode; count?: number; action?: string; onAction?: () => void }) => (
  <div className="toast" role="status">
    <span>{text}</span>
    {count > 1 && <b className="toast-count">×{count}</b>}
    {action && <button onClick={onAction}>{action}</button>}
  </div>
)
