// The sheet of the sketch editor: paper, paint, live stroke and the perspective overlay, with pan, zoom, pen and keys.
import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { SketchEngine, fibre, tools, type Sample, type Tool, type ToolId } from './engine'
import { chooseDirection, drawGuides, type Guides, type Point } from './perspective'
import './sketch.css'

interface View { s: number; x: number; y: number }
const fibreURL = fibre.toDataURL()

export interface PenInfo { type: string; pressure: number; tiltX: number; tiltY: number }

export function SketchCanvas({ width, height, paper, tool, color, guides, onGuides, engine, sheetKey, active, onPen, onTool, onSize, onOpacity }: {
  width: number; height: number; paper: string; tool: Tool; color: string
  guides: Guides; onGuides: (g: Guides) => void
  engine: React.MutableRefObject<SketchEngine | null>; sheetKey: number; active: boolean
  onPen: (pen: PenInfo) => void; onTool: (id: ToolId) => void; onSize: (factor: number) => void; onOpacity: (value: number) => void
}) {
  const host = useRef<HTMLDivElement>(null)
  const paint = useRef<HTMLCanvasElement>(null)
  const buffer = useRef<HTMLCanvasElement>(null)
  const overlay = useRef<HTMLCanvasElement>(null)
  const [view, setView] = useState<View>({ s: 1, x: 0, y: 0 })
  const [size, setSize] = useState({ w: 1, h: 1 })
  const live = useRef({ view, guides, tool, color, space: false, shift: false, penSeen: false })
  live.current = { ...live.current, view, guides, tool, color }
  const gesture = useRef<
    | { kind: 'pan'; x: number; y: number; view: View }
    | { kind: 'handle'; index: number }
    | { kind: 'draw'; start: Sample; last: Sample; lock: { ux: number; uy: number } | 'free' | null; shift: boolean }
    | null
  >(null)

  useLayoutEffect(() => {
    if (!engine.current && paint.current && buffer.current) engine.current = new SketchEngine(paint.current, buffer.current)
    const observer = new ResizeObserver(([entry]) => setSize({ w: entry.contentRect.width, h: entry.contentRect.height }))
    observer.observe(host.current!)
    return () => observer.disconnect()
  }, [engine])

  const fit = () => {
    const s = Math.min((size.w - 48) / width, (size.h - 48) / height)
    setView({ s, x: (size.w - width * s) / 2, y: (size.h - height * s) / 2 })
  }
  useEffect(() => { engine.current?.resize(width, height) }, [engine, width, height, sheetKey])
  useEffect(() => { if (size.w > 1) fit() }, [width, height, sheetKey, size.w > 1]) // eslint-disable-line react-hooks/exhaustive-deps

  const toSheet = (cx: number, cy: number): Point => {
    const r = host.current!.getBoundingClientRect(), v = live.current.view
    return { x: (cx - r.left - v.x) / v.s, y: (cy - r.top - v.y) / v.s }
  }
  const toScreen = (p: Point): Point => ({ x: p.x * view.s + view.x, y: p.y * view.s + view.y })

  // Guides in screen space
  useEffect(() => {
    const c = overlay.current!; const d = devicePixelRatio || 1
    c.width = size.w * d; c.height = size.h * d
    const ctx = c.getContext('2d')!; ctx.setTransform(d, 0, 0, d, 0, 0)
    const css = getComputedStyle(document.documentElement)
    drawGuides(ctx, guides, size, toScreen, width, view.s, {
      handle: '#ffffff', locked: css.getPropertyValue('--color-inkTertiary').trim() || '#888', label: '#ffffff',
      bearing: css.getPropertyValue('--color-signal').trim() || '#b3412e',
    })
  })

  const sample = (e: PointerEvent | React.PointerEvent, prev?: Sample): Sample => {
    const p = toSheet(e.clientX, e.clientY)
    let pr = e.pressure
    if (e.pointerType !== 'pen') {               // mouse and trackpad: pressure from speed
      const v = prev ? Math.hypot(p.x - prev.x, p.y - prev.y) / Math.max(1, e.timeStamp - prev.t) : 0
      pr = Math.max(0.3, Math.min(1, 1 - v * 0.25)); if (prev) pr = prev.p * 0.7 + pr * 0.3
    }
    return { x: p.x, y: p.y, p: pr || 0.5, t: e.timeStamp }
  }
  const report = (e: PointerEvent | React.PointerEvent) => onPen({ type: e.pointerType, pressure: e.pressure, tiltX: e.tiltX || 0, tiltY: e.tiltY || 0 })

  const down = (e: React.PointerEvent) => {
    report(e); if (e.pointerType === 'pen') live.current.penSeen = true
    e.currentTarget.setPointerCapture(e.pointerId)
    const L = live.current
    if (L.space || e.button === 1 || (e.pointerType === 'touch' && L.penSeen)) { gesture.current = { kind: 'pan', x: e.clientX, y: e.clientY, view: L.view }; return }
    if (L.guides.visible && !L.guides.locked) {
      const r = host.current!.getBoundingClientRect()
      const index = L.guides.points.findIndex((v) => { const s = toScreen(v); return Math.hypot(s.x - (e.clientX - r.left), s.y - (e.clientY - r.top)) < 12 })
      if (index >= 0) { gesture.current = { kind: 'handle', index }; return }
    }
    if (L.tool.kind === 'bearing') {
      const p = toSheet(e.clientX, e.clientY), g = L.guides
      onGuides(g.pending ? { ...g, bearings: [...g.bearings, [g.pending, p]], pending: null } : { ...g, pending: p })
      return
    }
    const eng = engine.current; if (!eng) return
    const s = sample(e)
    Object.assign(buffer.current!.style, eng.previewStyle(L.tool))
    eng.begin(L.tool, L.color, s)
    gesture.current = { kind: 'draw', start: s, last: s, lock: null, shift: e.shiftKey }
  }

  const move = (e: React.PointerEvent) => {
    const g = gesture.current
    if (e.pointerType === 'pen' || g) report(e)
    if (!g) return
    if (g.kind === 'pan') { setView({ ...g.view, x: g.view.x + e.clientX - g.x, y: g.view.y + e.clientY - g.y }); return }
    if (g.kind === 'handle') {
      const points = live.current.guides.points.slice(); points[g.index] = toSheet(e.clientX, e.clientY)
      onGuides({ ...live.current.guides, points }); return
    }
    const events = e.nativeEvent.getCoalescedEvents?.() ?? []
    for (const ce of events.length ? events : [e.nativeEvent]) {
      let s = sample(ce, g.last)
      const G = live.current.guides
      if (G.visible && G.magnetic !== (g.shift || live.current.shift)) {
        if (!g.lock) {
          if (Math.hypot(s.x - g.start.x, s.y - g.start.y) * live.current.view.s < 8) continue
          g.lock = chooseDirection(G, g.start, s) ?? 'free'
        }
        if (g.lock !== 'free') { const k = (s.x - g.start.x) * g.lock.ux + (s.y - g.start.y) * g.lock.uy; s = { ...s, x: g.start.x + g.lock.ux * k, y: g.start.y + g.lock.uy * k } }
      }
      engine.current?.add(s); g.last = s
    }
  }

  const up = () => {
    const g = gesture.current; gesture.current = null
    if (g?.kind === 'draw') engine.current?.end()
  }

  // Wheel: scroll pans, ⌘ or pinch zooms around the pointer
  useEffect(() => {
    const el = host.current!
    const wheel = (event: WheelEvent) => {
      event.preventDefault()
      const r = el.getBoundingClientRect(), px = event.clientX - r.left, py = event.clientY - r.top
      setView((v) => {
        if (event.ctrlKey || event.metaKey) {
          const s = Math.min(8, Math.max(0.1, v.s * Math.exp(-event.deltaY * 0.01)))
          return { s, x: px - ((px - v.x) * s) / v.s, y: py - ((py - v.y) * s) / v.s }
        }
        return { ...v, x: v.x - event.deltaX, y: v.y - event.deltaY }
      })
    }
    el.addEventListener('wheel', wheel, { passive: false })
    return () => el.removeEventListener('wheel', wheel)
  }, [])

  // Keys like the usual drawing programs
  useEffect(() => {
    if (!active) return
    const keydown = (e: KeyboardEvent) => {
      if ((e.target as HTMLElement)?.closest('input, textarea')) return
      if (e.key === 'Shift') live.current.shift = true
      if (e.code === 'Space') { live.current.space = true; e.preventDefault(); return }
      if (e.metaKey && e.key.toLowerCase() === 'z') { e.preventDefault(); if (e.shiftKey) engine.current?.redo(); else engine.current?.undo(); return }
      if (e.metaKey && (e.key === '+' || e.key === '=' || e.key === '-')) { e.preventDefault(); setView((v) => ({ ...v, s: v.s * (e.key === '-' ? 0.8 : 1.25) })); return }
      if (e.metaKey && e.key === '0') { e.preventDefault(); fit(); return }
      if (e.metaKey || e.ctrlKey || e.altKey) return
      const k = e.key.toLowerCase()
      const t = tools.find((x) => x.key === k); if (t) { onTool(t.id); return }
      if (e.key === '[' || e.key === ']') onSize(e.key === ']' ? 1.2 : 1 / 1.2)
      if (/^[0-9]$/.test(e.key)) onOpacity(e.key === '0' ? 1 : Number(e.key) / 10)
      if (k === 'h') onGuides({ ...live.current.guides, visible: !live.current.guides.visible })
      if (k === 'g') onGuides({ ...live.current.guides, magnetic: !live.current.guides.magnetic })
    }
    const keyup = (e: KeyboardEvent) => { if (e.code === 'Space') live.current.space = false; if (e.key === 'Shift') live.current.shift = false }
    window.addEventListener('keydown', keydown); window.addEventListener('keyup', keyup)
    return () => { window.removeEventListener('keydown', keydown); window.removeEventListener('keyup', keyup) }
  })

  return (
    <div ref={host} className="sketch-stage" onPointerDown={down} onPointerMove={move} onPointerUp={up} onPointerCancel={up} onDoubleClick={(e) => { if (e.altKey) fit() }}>
      <div className="sketch-paper" style={{ width, height, transform: `translate(${view.x}px, ${view.y}px) scale(${view.s})`, background: `url(${fibreURL}), ${paper}` }}>
        <canvas ref={paint} className="sketch-paint" />
        <canvas ref={buffer} className="sketch-paint" />
      </div>
      <canvas ref={overlay} className="sketch-overlay" style={{ width: size.w, height: size.h }} />
    </div>
  )
}
