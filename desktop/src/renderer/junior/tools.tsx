// Tools on glass: the glass layer, tool sheet, symbol group, slider, swatches, tick dial, mode bar and tool tray.
import { type KeyboardEvent, type PointerEvent, type ReactNode, useRef } from 'react'
import { cx, Glyph, type Icon } from './basics'
import './tools.css'

/** The glass layer: blurs what lies behind, glazes it, and rims it. Everything that floats over content sits on one. */
export const GlassPanel = ({ children, round, className }: { children: ReactNode; round?: boolean; className?: string }) => (
  <div className={cx('glass', round && 'round', className)}>{children}</div>
)

export type ToolSheetProps = { title: ReactNode; lead?: ReactNode; trail?: ReactNode; children: ReactNode }

/** A glass sheet for one tool: centered title, a button on each side, the tool below. */
export const ToolSheet = ({ title, lead, trail, children }: ToolSheetProps) => (
  <GlassPanel className="tool-sheet">
    <header className="tool-sheet-head">
      <span>{lead}</span>
      <h3>{title}</h3>
      <span>{trail}</span>
    </header>
    {children}
  </GlassPanel>
)

/** Symbol buttons that belong together, on one glass capsule. */
export const SymbolGroup = ({ children }: { children: ReactNode }) => (
  <GlassPanel round className="symbol-group">
    {children}
  </GlassPanel>
)

const clamp = (value: number, min: number, max: number, step: number) => {
  const snapped = step > 0 ? min + Math.round((value - min) / step) * step : value
  return Math.min(max, Math.max(min, snapped))
}

const keyStep = (event: KeyboardEvent, value: number, step: number, set: (v: number) => void) => {
  const by = { ArrowRight: step, ArrowUp: step, ArrowLeft: -step, ArrowDown: -step }[event.key]
  if (by === undefined) return
  event.preventDefault()
  set(value + by)
}

export type SliderProps = {
  label: string
  value: number
  min: number
  max: number
  step?: number
  /** A CSS background for the track, e.g. a gradient of the channel. Without it the track fills in ink. */
  track?: string
  /** How the value reads in its box, e.g. "23 %". */
  format?: (value: number) => string
  onChange: (value: number) => void
}

/** A labelled slider with its value in a box beside it. Drag, click or use the arrow keys. */
export function Slider({ label, value, min, max, step = 1, track, format = String, onChange }: SliderProps) {
  const rail = useRef<HTMLDivElement>(null)
  const share = max > min ? (value - min) / (max - min) : 0
  const set = (v: number) => onChange(clamp(v, min, max, step))
  const follow = (event: PointerEvent) => {
    const box = rail.current!.getBoundingClientRect()
    set(min + ((event.clientX - box.left) / box.width) * (max - min))
  }
  return (
    <div className="slider">
      <span className="slider-label">{label}</span>
      <div className="slider-line">
        <div
          ref={rail}
          className={cx('slider-track', !track && 'plain')}
          style={{ background: track, ['--share' as string]: share }}
          role="slider"
          tabIndex={0}
          aria-label={label}
          aria-valuemin={min}
          aria-valuemax={max}
          aria-valuenow={value}
          aria-valuetext={format(value)}
          onPointerDown={(event) => {
            event.currentTarget.setPointerCapture(event.pointerId)
            follow(event)
          }}
          onPointerMove={(event) => event.buttons === 1 && follow(event)}
          onKeyDown={(event) => keyStep(event, value, step, set)}
        >
          <i className="slider-knob" />
        </div>
        <span className="slider-value">{format(value)}</span>
      </div>
    </div>
  )
}

export type SwatchGridProps = { rows: string[][]; value?: string; onChange: (color: string) => void }

/** A grid of colours, edge to edge; the chosen one carries a ring. Colours come from the consumer. */
export const SwatchGrid = ({ rows, value, onChange }: SwatchGridProps) => (
  <div className="swatch-grid" role="radiogroup" style={{ gridTemplateColumns: `repeat(${rows[0]?.length ?? 1}, 1fr)` }}>
    {rows.flat().map((color, index) => (
      <button
        key={index}
        role="radio"
        aria-checked={color === value}
        aria-label={color}
        className={cx('swatch-cell', color === value && 'on')}
        style={{ background: color }}
        onClick={() => onChange(color)}
      />
    ))}
  </div>
)

export type SwatchesProps = {
  colors: string[]
  names?: string[]
  value?: string
  onChange: (color: string) => void
  onAdd?: () => void
  addHelp?: string
}

/** A row of round colours, e.g. the colours in use; optional add button at the end. */
export const Swatches = ({ colors, names = [], value, onChange, onAdd, addHelp }: SwatchesProps) => (
  <div className="swatches" role="radiogroup">
    {colors.map((color, index) => (
      <button
        key={index}
        role="radio"
        aria-checked={color === value}
        aria-label={names[index] ?? color}
        className={cx('swatch', color === value && 'on')}
        onClick={() => onChange(color)}
      >
        <i style={{ background: color }} />
      </button>
    ))}
    {onAdd && (
      <button className="swatch add" aria-label={addHelp} title={addHelp} onClick={onAdd}>
        <Glyph icon="plus" small />
      </button>
    )}
  </div>
)

export type TickDialProps = { value: number; min: number; max: number; step?: number; label: string; onChange: (value: number) => void }

/** A scale that slides under a fixed centre line: drag it sideways, or use the arrow keys. Every count-sliderCoarseStep-th tick is long. */
export function TickDial({ value, min, max, step = 1, label, onChange }: TickDialProps) {
  const start = useRef<{ x: number; value: number } | null>(null)
  const set = (v: number) => onChange(clamp(v, min, max, step))
  const coarse = Number(getComputedStyle(document.documentElement).getPropertyValue('--count-sliderCoarseStep')) || 1
  const ticks = []
  for (let v = min; v <= max; v += step) ticks.push(v)
  return (
    <div className="tick-dial">
      <span className="tick-badge">{value}</span>
      <div
        className="tick-window"
        role="slider"
        tabIndex={0}
        aria-label={label}
        aria-valuemin={min}
        aria-valuemax={max}
        aria-valuenow={value}
        onPointerDown={(event) => {
          event.currentTarget.setPointerCapture(event.pointerId)
          start.current = { x: event.clientX, value }
        }}
        onPointerMove={(event) => {
          if (!start.current || event.buttons !== 1) return
          const pitch = parseFloat(getComputedStyle(event.currentTarget).getPropertyValue('--tick-pitch')) || 1
          set(start.current.value - ((event.clientX - start.current.x) / pitch) * step)
        }}
        onPointerUp={() => (start.current = null)}
        onKeyDown={(event) => keyStep(event, value, step, set)}
      >
        <div className="tick-scale" style={{ ['--offset' as string]: (value - min) / step }}>
          {ticks.map((v, index) => (
            <i key={v} className={cx(index % coarse === 0 && 'major', v === 0 && 'zero')} />
          ))}
        </div>
        <b className="tick-centre" />
      </div>
    </div>
  )
}

export type ModeItem = { id: string; icon: Icon; label: string }
export type ModeBarProps = { items: ModeItem[]; value: string; onChange: (id: string) => void }

/** The modes of one tool on a glass capsule: symbol over word, the chosen one in ink. */
export const ModeBar = ({ items, value, onChange }: ModeBarProps) => (
  <GlassPanel round className="mode-bar">
    <div role="tablist">
      {items.map((item) => (
        <button
          key={item.id}
          role="tab"
          aria-selected={item.id === value}
          className={cx(item.id === value && 'on')}
          onClick={() => onChange(item.id)}
        >
          <Glyph icon={item.icon} />
          <span>{item.label}</span>
        </button>
      ))}
    </div>
  </GlassPanel>
)

export type ToolItem = { id: string; icon: Icon; help: string }
export type ToolTrayProps = { tools: ToolItem[]; value: string; onChange: (id: string) => void; trail?: ReactNode }

/** The tray of drawing tools on glass: the chosen tool rises out of the row. Extras (colour, add) sit at the end. */
export const ToolTray = ({ tools, value, onChange, trail }: ToolTrayProps) => (
  <GlassPanel className="tool-tray">
    <div role="radiogroup">
      {tools.map((tool) => (
        <button
          key={tool.id}
          role="radio"
          aria-checked={tool.id === value}
          aria-label={tool.help}
          title={tool.help}
          className={cx('tool', tool.id === value && 'on')}
          onClick={() => onChange(tool.id)}
        >
          <Glyph icon={tool.icon} />
        </button>
      ))}
    </div>
    {trail && <span className="tool-trail">{trail}</span>}
  </GlassPanel>
)
