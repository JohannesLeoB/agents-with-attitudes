// The short note after a gesture, with an optional way back.
import type { ReactNode } from 'react'
import './toast.css'

export const Toast = ({ text, action, onAction }: { text: ReactNode; action?: string; onAction?: () => void }) => (
  <div className="toast" role="status">
    <span>{text}</span>
    {action && <button onClick={onAction}>{action}</button>}
  </div>
)
