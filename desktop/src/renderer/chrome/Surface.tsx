// Zoom and pan over an SVG world: pinch or ⌘-scroll zooms around the pointer, scroll and drag pan.
// A click without movement picks the element under the pointer that carries data-pick.
import { useCallback, useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'

export interface Box { x: number; y: number; w: number; h: number }
interface Pose { scale: number; x: number; y: number }

export function Surface({ world, children, fitKey, onPick }: { world: Box; children: ReactNode; fitKey: string; onPick?: (pick: string | undefined) => void }) {
  const host = useRef<HTMLDivElement>(null)
  const [size, setSize] = useState({ w: 1, h: 1 })
  const [pose, setPose] = useState<Pose>({ scale: 1, x: 0, y: 0 })
  const drag = useRef<{ x: number; y: number; pose: Pose } | null>(null)

  useLayoutEffect(() => {
    const el = host.current!
    const observer = new ResizeObserver(([entry]) => setSize({ w: entry.contentRect.width, h: entry.contentRect.height }))
    observer.observe(el)
    return () => observer.disconnect()
  }, [])

  const fit = useCallback(() => {
    const margin = 32
    const scale = Math.min((size.w - margin * 2) / world.w, (size.h - margin * 2) / world.h)
    setPose({ scale, x: (size.w - world.w * scale) / 2 - world.x * scale, y: (size.h - world.h * scale) / 2 - world.y * scale })
  }, [size.w, size.h, world.x, world.y, world.w, world.h])

  useEffect(() => { fit() }, [fitKey, size.w > 1, fit])

  useEffect(() => {
    const el = host.current!
    const wheel = (event: WheelEvent) => {
      event.preventDefault()
      const rect = el.getBoundingClientRect()
      const px = event.clientX - rect.left, py = event.clientY - rect.top
      setPose((p) => {
        if (event.ctrlKey || event.metaKey) {
          const factor = Math.exp(-event.deltaY * 0.01)
          const scale = Math.min(Math.max(p.scale * factor, 0.001), 1000)
          const k = scale / p.scale
          return { scale, x: px - (px - p.x) * k, y: py - (py - p.y) * k }
        }
        return { ...p, x: p.x - event.deltaX, y: p.y - event.deltaY }
      })
    }
    el.addEventListener('wheel', wheel, { passive: false })
    return () => el.removeEventListener('wheel', wheel)
  }, [])

  return (
    <div
      ref={host}
      className="surface"
      onPointerDown={(e) => { drag.current = { x: e.clientX, y: e.clientY, pose }; e.currentTarget.setPointerCapture(e.pointerId) }}
      onPointerMove={(e) => {
        const d = drag.current
        if (d) setPose({ ...d.pose, x: d.pose.x + e.clientX - d.x, y: d.pose.y + e.clientY - d.y })
      }}
      onPointerUp={(e) => {
        const d = drag.current
        drag.current = null
        if (!d || !onPick || Math.hypot(e.clientX - d.x, e.clientY - d.y) > 3) return
        const hit = document.elementFromPoint(e.clientX, e.clientY)?.closest('[data-pick]')
        onPick(hit?.getAttribute('data-pick') ?? undefined)
      }}
      onDoubleClick={fit}
    >
      <svg width={size.w} height={size.h}>
        <g transform={`translate(${pose.x} ${pose.y}) scale(${pose.scale})`}>{children}</g>
      </svg>
    </div>
  )
}
