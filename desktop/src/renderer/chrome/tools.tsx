// Tools on glass: the glass layer, slider, swatches and tool tray.
import { type KeyboardEvent, type PointerEvent, type ReactNode, useRef, useState } from 'react'
import { cx, Glyph, type Icon } from './basics'
import { NumberField } from './fields'
import './tools.css'

/** The glass layer: blurs what lies behind, glazes it, and rims it. Everything that floats over content sits on one. */
export const GlassPanel = ({ children, round, className }: { children: ReactNode; round?: boolean; className?: string }) => (
  <div className={cx('glass', round && 'round', className)}>{children}</div>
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
  /** With a unit the box is a field: the slider is the gesture over `min`..`max`, the field takes any value above 0, also beyond the slider's travel. */
  unit?: string
  /** `release`: a drag shows its live value and calls `onChange` once, when the pointer lets go, so it is one change. */
  commit?: 'release'
  onChange: (value: number) => void
}

/** A labelled slider with its value in a box beside it. Drag, click or use the arrow keys. */
export function Slider({ label, value: stored, min, max, step = 1, track, format = String, unit, commit, onChange }: SliderProps) {
  const rail = useRef<HTMLDivElement>(null)
  const [live, setLive] = useState<number | null>(null)
  const value = live ?? stored
  const share = max > min ? Math.min(1, Math.max(0, (value - min) / (max - min))) : 0
  const set = (v: number) => (commit === 'release' ? setLive(clamp(v, min, max, step)) : onChange(clamp(v, min, max, step)))
  const release = () => {
    if (commit !== 'release' || live === null) return
    const done = live
    setLive(null)
    if (done !== stored) onChange(done)
  }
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
          onPointerUp={release}
          onPointerCancel={() => setLive(null)}
          onKeyDown={(event) => keyStep(event, value, step, (v) => onChange(clamp(v, min, max, step)))}
        >
          <i className="slider-knob" />
        </div>
        {unit ? (
          <NumberField label={label} value={value} unit={unit} above={0} onCommit={(next) => next !== undefined && onChange(next)} />
        ) : (
          <span className="slider-value">{format(value)}</span>
        )}
      </div>
    </div>
  )
}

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
