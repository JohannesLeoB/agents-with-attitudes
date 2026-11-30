// The smallest parts: glyph, mark, the two buttons, chip, the empty-state note and the toast.
import type { ComponentProps, MouseEvent, ReactNode } from 'react'
import paths from '@resources/icons.json'
import './basics.css'

/** Stroke glyphs in a 16-unit box. The paths live in Resources/icons.json, the one source. */
export const icons: Record<string, string> = paths
export type Icon = keyof typeof paths
export type Logo = { src: string; kind: 'mark' | 'wide' | 'full'; ground?: string }

export const cx = (...names: (string | false | undefined)[]) => names.filter(Boolean).join(' ')

/** A stroke glyph on the 16-unit grid, drawn in the current colour. `small` for buttons and chips. */
export const Glyph = ({ icon, small }: { icon: Icon; small?: boolean }) => (
  <svg className={cx('glyph', small && 'small')} viewBox="0 0 16 16" aria-hidden="true">
    <path d={icons[icon]} />
  </svg>
)

export type MarkProps = { icon?: Icon; letters?: string; logo?: Logo; filled?: boolean; signal?: boolean; color?: string }

/** Round sign at the start of a row, tile or head. `color` fills it, e.g. a project's own colour from its data. */
export const Mark = ({ icon, letters, logo, filled, signal, color }: MarkProps) => (
  <span className={cx('mark', filled && 'filled', signal && 'signal')} style={{ background: logo?.ground ?? color }}>
    {logo ? <img className={logo.kind} src={logo.src} alt="" /> : icon ? <Glyph icon={icon} /> : letters}
  </span>
)

export type SymbolButtonProps = Omit<ComponentProps<'button'>, 'onClick'> & {
  icon: Icon
  /** Tooltip and accessible name. */
  help: string
  onClick?: (event: MouseEvent) => void
  on?: boolean
  signal?: boolean
  bare?: boolean
}

/** Round button with one glyph. Its click does not reach the row beneath. */
export const SymbolButton = ({ icon, help, onClick, on, signal, bare, ...rest }: SymbolButtonProps) => (
  <button
    {...rest}
    className={cx('symbol', on && 'on', signal && 'signal', bare && 'bare')}
    title={help}
    aria-label={help}
    aria-pressed={on}
    onClick={(event) => {
      event.stopPropagation()
      onClick?.(event)
    }}
  >
    <Glyph icon={icon} />
  </button>
)

export type TextButtonProps = {
  children: ReactNode
  onClick?: (event: MouseEvent) => void
  onContextMenu?: (event: MouseEvent) => void
  accent?: boolean
  signal?: boolean
  disabled?: boolean
  icon?: Icon
}

/** Pill button with a verb. `accent` for the one main action of a surface, `signal` for delete, `disabled` while there is nothing to do. */
export const TextButton = ({ children, onClick, onContextMenu, accent, signal, disabled, icon }: TextButtonProps) => (
  <button className={cx('text-button', accent && 'accent', signal && 'signal')} disabled={disabled} onClick={onClick} onContextMenu={onContextMenu}>
    {icon && <Glyph icon={icon} small />}
    {children}
  </button>
)

export type ChipProps = { children: ReactNode; icon?: Icon; onClick?: (event: MouseEvent) => void; on?: boolean; filled?: boolean }

/** Without `onClick` a chip only shows; with it, it is a button and `on` marks the chosen one. `filled` is the quiet third state between outlined (the default) and `on` (inverted): a well-coloured chip without a contour, e.g. a status that is proposed but not yet decided. */
export const Chip = ({ children, icon, onClick, on, filled }: ChipProps) => (
  <span
    className={cx('chip', on && 'on', filled && 'filled', !!onClick && 'clickable')}
    role={onClick ? 'button' : undefined}
    tabIndex={onClick ? 0 : undefined}
    onClick={
      onClick &&
      ((event) => {
        event.stopPropagation()
        onClick(event)
      })
    }
  >
    {icon && <Glyph icon={icon} small />}
    {children}
  </span>
)

/** What an empty lane or card says, with an optional way out. */
export const Placeholder = ({ text, children }: { text: string; children?: ReactNode }) => (
  <div className="placeholder">
    <p>{text}</p>
    {children}
  </div>
)

/** A key cap: names the key a hint speaks of, e.g. the return key in a footer. */
/** Figures of equal width, so a running clock does not jump. */
export const Digits = ({ children }: { children: ReactNode }) => <span className="digits">{children}</span>

export const Kbd = ({ children }: { children: ReactNode }) => <kbd className="kbd">{children}</kbd>

/** The short note after a gesture, at the bottom centre, with an optional way back (`action`). */
export const Toast = ({ text, count = 1, action, onAction }: { text: ReactNode; count?: number; action?: string; onAction?: () => void }) => (
  <div className="toast" role="status">
    <span>{text}</span>
    {count > 1 && <b className="toast-count">×{count}</b>}
    {action && <button onClick={onAction}>{action}</button>}
  </div>
)
