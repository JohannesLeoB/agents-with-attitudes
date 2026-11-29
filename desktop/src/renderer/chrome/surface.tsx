// Zoom and pan over an SVG world in millimetres: pinch or ⌘-scroll zooms around the pointer, scroll and drag pan,
// double click fits. A click without movement picks the element under the pointer that carries data-pick.
import { type ComponentProps, type ReactNode, useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { cx } from './basics'
import { token } from '../core/format'
import { createStore } from '../core/store'
import './surface.css'

export type Box = { x: number; y: number; w: number; h: number }
type Pose = { scale: number; x: number; y: number }

/** Where the user left each surface, by its `poseKey`; it survives a restart as long as the drawing is the same (its `fitKey`). */
const poses = createStore('surface-poses', { of: {} as Record<string, { fit: string; pose: Pose }> })


/** The dotted well a drawing sits in. */
export const CanvasWell = ({ children }: { children: ReactNode }) => <div className="canvas-well">{children}</div>

/** The well of a drawing that is painted on canvases and answers the pointer itself: plain colour, the pointer drawn as `cursor`. Its canvases fill it; overlays sit over them. */
export const CanvasStage = ({ cursor = 'crosshair', ...rest }: Omit<ComponentProps<'div'>, 'className'> & { cursor?: 'crosshair' | 'grab' }) => (
  <div className={cx('canvas-well', 'stage', cursor)} {...rest} />
)

/** Zoom and pan over an SVG world in millimetres: pinch or ⌘-scroll zooms around the pointer, scroll and drag pan, double click fits. A click without movement picks the element that carries data-pick. */
export function Surface({ world, children, fitKey, poseKey, onPick, onDouble }: {
  world: Box
  children: ReactNode
  /** Fits the world again whenever this changes. */
  fitKey: string
  /** Names this surface: its zoom and pan are kept under it and come back after a restart. */
  poseKey?: string
  /** A double click does this instead of fitting the world. */
  onDouble?: () => void
  onPick?: (pick: string | undefined) => void
}) {
  const host = useRef<HTMLDivElement>(null)
  const [size, setSize] = useState({ w: 1, h: 1 })
  const [pose, setPose] = useState<Pose>({ scale: 1, x: 0, y: 0 })
  const drag = useRef<{ x: number; y: number; pose: Pose } | null>(null)
  const moved = useRef(false)
  const keep = (next: Pose | undefined) => {
    if (!poseKey) return
    poses.set((state) => {
      const rest = Object.fromEntries(Object.entries(state.of).filter(([key]) => key !== poseKey))
      return { of: next ? { ...rest, [poseKey]: { fit: fitKey, pose: next } } : rest }
    })
  }

  useLayoutEffect(() => {
    const observer = new ResizeObserver(([entry]) => setSize({ w: entry.contentRect.width, h: entry.contentRect.height }))
    observer.observe(host.current!)
    return () => observer.disconnect()
  }, [])

  const fit = useCallback(() => {
    const margin = token('--size-32', host.current!)
    const scale = Math.min((size.w - margin * 2) / world.w, (size.h - margin * 2) / world.h)
    setPose({ scale, x: (size.w - world.w * scale) / 2 - world.x * scale, y: (size.h - world.h * scale) / 2 - world.y * scale })
  }, [size.w, size.h, world.x, world.y, world.w, world.h])

  useEffect(() => {
    const saved = poseKey ? poses.get().of[poseKey] : undefined
    moved.current = false
    if (saved && saved.fit === fitKey && size.w > 1) setPose(saved.pose)
    else fit()
  }, [fitKey, size.w > 1, fit])
  useEffect(() => {
    if (moved.current) keep(pose)
  }, [pose])

  useEffect(() => {
    const element = host.current!
    const wheel = (event: WheelEvent) => {
      event.preventDefault()
      const rect = element.getBoundingClientRect()
      const px = event.clientX - rect.left
      const py = event.clientY - rect.top
      setPose((p) => {
        moved.current = true
        if (!event.ctrlKey && !event.metaKey) return { ...p, x: p.x - event.deltaX, y: p.y - event.deltaY }
        const scale = p.scale * Math.exp(-event.deltaY * 0.01)
        const k = scale / p.scale
        return { scale, x: px - (px - p.x) * k, y: py - (py - p.y) * k }
      })
    }
    element.addEventListener('wheel', wheel, { passive: false })
    return () => element.removeEventListener('wheel', wheel)
  }, [])

  return (
    <div
      ref={host}
      className="surface"
      onPointerDown={(event) => {
        drag.current = { x: event.clientX, y: event.clientY, pose }
        event.currentTarget.setPointerCapture(event.pointerId)
      }}
      onPointerMove={(event) => {
        const d = drag.current
        if (d) {
          moved.current = true
          setPose({ ...d.pose, x: d.pose.x + event.clientX - d.x, y: d.pose.y + event.clientY - d.y })
        }
      }}
      onPointerUp={(event) => {
        const d = drag.current
        drag.current = null
        const still = token('--size-4', event.currentTarget)
        if (!d || !onPick || Math.hypot(event.clientX - d.x, event.clientY - d.y) > still) return
        const hit = document.elementFromPoint(event.clientX, event.clientY)?.closest('[data-pick]')
        onPick(hit?.getAttribute('data-pick') ?? undefined)
      }}
      onDoubleClick={() => {
        if (onDouble) return onDouble()
        moved.current = false
        keep(undefined)
        fit()
      }}
    >
      <svg width={size.w} height={size.h}>
        <g transform={`translate(${pose.x} ${pose.y}) scale(${pose.scale})`}>{children}</g>
      </svg>
    </div>
  )
}
