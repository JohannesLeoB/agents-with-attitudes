// Perspective guides: any number of vanishing points, horizon, snapping, the bearing solver and the third point.
export interface Point { x: number; y: number }
export type GuideMode = '1' | '2' | '3' | 'n'

export interface Guides {
  mode: GuideMode
  points: Point[]
  visible: boolean
  magnetic: boolean
  locked: boolean
  density: number
  strength: number
  color: string
  bearings: [Point, Point][]
  pending: Point | null
}

export function startPoints(mode: GuideMode, width: number, height: number, current: Point[] = []): Point[] {
  const y = height * 0.42
  if (mode === '1') return [{ x: width / 2, y }]
  if (mode === '2') return [{ x: -width * 0.25, y }, { x: width * 1.25, y }]
  if (mode === '3') return [{ x: -width * 0.25, y }, { x: width * 1.25, y }, { x: width / 2, y: height * 2.6 }]
  return current.length ? current : [{ x: -width * 0.25, y }, { x: width * 1.25, y }]
}

/** Directions a stroke can snap to from a start point: towards each vanishing point, plus vertical (and horizontal at one point). */
export function snapDirections(g: Guides, from: Point): number[] {
  const out = g.points.map((v) => Math.atan2(v.y - from.y, v.x - from.x))
  if (g.mode !== '3') out.push(Math.PI / 2)
  if (g.mode === '1') out.push(0)
  return out
}

/** Picks the guide direction within the angle limit that best matches the stroke's first movement; null means draw freely. */
export function chooseDirection(g: Guides, from: Point, to: Point, limitDegrees = 12): { ux: number; uy: number } | null {
  const a = Math.atan2(to.y - from.y, to.x - from.x)
  let best: number | null = null, bestDiff = (limitDegrees * Math.PI) / 180
  for (const r of snapDirections(g, from)) {
    const diff = Math.abs(((((a - r) % Math.PI) + Math.PI * 1.5) % Math.PI) - Math.PI / 2)
    if (diff < bestDiff) { bestDiff = diff; best = r }
  }
  return best === null ? null : { ux: Math.cos(best), uy: Math.sin(best) }
}

/** Vanishing point from bearing lines: least squares over a x + b y + c = 0 with unit normals, weighted by length. */
export function solveBearings(lines: [Point, Point][]): { point: Point; rms: number } | null {
  let saa = 0, sab = 0, sbb = 0, sac = 0, sbc = 0, total = 0
  const rows: [number, number, number, number][] = []
  for (const [p, q] of lines) {
    let a = p.y - q.y, b = q.x - p.x; const n = Math.hypot(a, b); if (n < 1) continue
    a /= n; b /= n; const c = -(a * p.x + b * p.y)
    saa += n * a * a; sab += n * a * b; sbb += n * b * b; sac += n * a * c; sbc += n * b * c; total += n
    rows.push([a, b, c, n])
  }
  const det = saa * sbb - sab * sab
  if (rows.length < 2 || Math.abs(det) < 1e-6 * (saa + sbb) * (saa + sbb)) return null
  const x = (-sac * sbb + sbc * sab) / det, y = (-sbc * saa + sac * sab) / det
  const rms = Math.sqrt(rows.reduce((s, [a, b, c, w]) => s + w * (a * x + b * y + c) ** 2, 0) / total)
  return { point: { x, y }, rms }
}

/** Third vanishing point from two, with the principal point at the sheet centre (orthocentre relation). */
export function thirdPoint(v1: Point, v2: Point, principal: Point): { point: Point; focal: number } | null {
  const f2 = -((v1.x - principal.x) * (v2.x - principal.x) + (v1.y - principal.y) * (v2.y - principal.y))
  if (f2 <= 0) return null
  let nx = -(v2.y - v1.y), ny = v2.x - v1.x; const l = Math.hypot(nx, ny); nx /= l; ny /= l
  const dn = nx * (v1.x - principal.x) + ny * (v1.y - principal.y); if (Math.abs(dn) < 1e-6) return null
  const t = -f2 / dn
  return { point: { x: principal.x + nx * t, y: principal.y + ny * t }, focal: Math.sqrt(f2) }
}

/** Draws guides in screen space; toScreen maps sheet coordinates to the overlay. */
export function drawGuides(ctx: CanvasRenderingContext2D, g: Guides, size: { w: number; h: number }, toScreen: (p: Point) => Point, sheetWidth: number, scale: number, colors: { handle: string; locked: string; bearing: string; label: string }) {
  ctx.clearRect(0, 0, size.w, size.h)
  const reach = Math.hypot(size.w, size.h) * 2
  if (g.visible) {
    ctx.globalAlpha = g.strength; ctx.strokeStyle = g.color; ctx.lineWidth = 1; ctx.beginPath()
    for (const v of g.points) {
      const s = toScreen(v)
      for (let i = 0; i < g.density; i++) { const a = (i / g.density) * Math.PI * 2; ctx.moveTo(s.x, s.y); ctx.lineTo(s.x + Math.cos(a) * reach, s.y + Math.sin(a) * reach) }
    }
    if (g.mode !== '3') {
      const step = Math.max(12, ((sheetWidth * scale) / g.density) * 2), origin = toScreen({ x: 0, y: 0 })
      for (let x = ((origin.x % step) + step) % step; x < size.w; x += step) { ctx.moveTo(x, 0); ctx.lineTo(x, size.h) }
    }
    ctx.stroke()
    ctx.globalAlpha = Math.min(1, g.strength * 2); ctx.lineWidth = 1.5; ctx.beginPath()
    if (g.mode === '1') { const a = toScreen(g.points[0]); ctx.moveTo(0, a.y); ctx.lineTo(size.w, a.y) }
    else if (g.points.length >= 2) {
      const a = toScreen(g.points[0]), b = toScreen(g.points[1]); const dx = b.x - a.x, dy = b.y - a.y, l = Math.hypot(dx, dy) || 1
      ctx.moveTo(a.x - (dx / l) * reach, a.y - (dy / l) * reach); ctx.lineTo(b.x + (dx / l) * reach, b.y + (dy / l) * reach)
    }
    ctx.stroke(); ctx.globalAlpha = 1
    g.points.forEach((v, i) => {
      const s = toScreen(v)
      ctx.fillStyle = g.locked ? colors.locked : g.color; ctx.strokeStyle = colors.handle; ctx.lineWidth = 2
      ctx.beginPath(); ctx.arc(s.x, s.y, 7, 0, Math.PI * 2); ctx.fill(); ctx.stroke()
      ctx.fillStyle = colors.label; ctx.font = '600 9px Geist, system-ui'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(String(i + 1), s.x, s.y + 0.5)
    })
  }
  ctx.strokeStyle = colors.bearing; ctx.fillStyle = colors.bearing; ctx.lineWidth = 1.5
  for (const [p, q] of g.bearings) {
    const a = toScreen(p), b = toScreen(q); ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke()
    for (const e of [a, b]) { ctx.beginPath(); ctx.arc(e.x, e.y, 3, 0, Math.PI * 2); ctx.fill() }
  }
  if (g.pending) { const a = toScreen(g.pending); ctx.beginPath(); ctx.arc(a.x, a.y, 4, 0, Math.PI * 2); ctx.fill() }
}
