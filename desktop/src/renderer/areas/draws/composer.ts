// Port of Order, Projection, Composer (view, isoDraw, board, cellDraw, dimension), Dimensioner.chain and HexColor.
// Coordinates on paper are millimetres; parts are millimetres in the kitchen's space (x right, y depth, z up).
import type { Part } from './model'
import type { IsoStyle, Packs } from './setup'

const epsilon = 1e-6

export type ViewKind = 'front' | 'back' | 'top' | 'left' | 'right' | 'iso' | 'perspective'
type Vec = [number, number, number]
type Viewer = { t: 'direction'; v: Vec } | { t: 'eye'; v: Vec }

const low = (p: Part, axis: number) => (axis === 0 ? p.x : axis === 1 ? p.y : p.z)
const high = (p: Part, axis: number) => (axis === 0 ? p.x + p.w : axis === 1 ? p.y + p.d : p.z + p.h)
const center = (p: Part, axis: number) => (low(p, axis) + high(p, axis)) / 2

// MARK: Order

function depth(p: Part, viewer: Viewer) {
  const [x, y, z] = viewer.v
  if (viewer.t === 'direction') return center(p, 0) * x + center(p, 1) * y + center(p, 2) * z
  const dx = center(p, 0) - x, dy = center(p, 1) - y, dz = center(p, 2) - z
  return Math.sqrt(dx * dx + dy * dy + dz * dz)
}

const side = (plane: number, value: number, viewer: Viewer) => (viewer.t === 'direction' ? -value : value - plane)

function compare(a: Part, b: Part, viewer: Viewer): number {
  let bNearer = false, aNearer = false, apart = false
  for (let axis = 0; axis < 3; axis++) {
    const v = viewer.v[axis]
    if (high(a, axis) <= low(b, axis) + epsilon) {
      apart = true
      const s = side((high(a, axis) + low(b, axis)) / 2, v, viewer)
      if (s > 0) bNearer = true; else if (s < 0) aNearer = true
    }
    if (high(b, axis) <= low(a, axis) + epsilon) {
      apart = true
      const s = side((high(b, axis) + low(a, axis)) / 2, v, viewer)
      if (s > 0) aNearer = true; else if (s < 0) bNearer = true
    }
  }
  if (!apart) {
    const da = depth(a, viewer), db = depth(b, viewer)
    return da !== db ? (da > db ? 1 : -1) : a.id < b.id ? 1 : -1
  }
  if (bNearer === aNearer) return 0
  return bNearer ? 1 : -1
}

function tarjan(next: number[][]): number[][] {
  const n = next.length
  let index = 0
  const indices = new Array(n).fill(-1), lowLink = new Array(n).fill(0), onStack = new Array(n).fill(false)
  const stack: number[] = [], result: number[][] = []
  const visit = (v: number) => {
    indices[v] = index; lowLink[v] = index; index++
    stack.push(v); onStack[v] = true
    for (const w of next[v]) {
      if (indices[w] < 0) { visit(w); lowLink[v] = Math.min(lowLink[v], lowLink[w]) }
      else if (onStack[w]) lowLink[v] = Math.min(lowLink[v], indices[w])
    }
    if (lowLink[v] === indices[v]) {
      const component: number[] = []
      for (;;) {
        const w = stack.pop()!
        onStack[w] = false
        component.push(w)
        if (w === v) break
      }
      result.push(component)
    }
  }
  for (let v = 0; v < n; v++) if (indices[v] < 0) visit(v)
  return result
}

function farToNear(parts: Part[], viewer: Viewer): Part[] {
  const ps = [...parts].sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0))
  const n = ps.length
  const next: number[][] = Array.from({ length: n }, () => [])
  for (let i = 0; i < n; i++) {
    for (let j = i + 1; j < n; j++) {
      const c = compare(ps[i], ps[j], viewer)
      if (c === 1) next[i].push(j); else if (c === -1) next[j].push(i)
    }
  }
  const components = tarjan(next)
  const owner = new Array(n).fill(0)
  components.forEach((members, c) => members.forEach((m) => { owner[m] = c }))
  const after = components.map(() => new Set<number>())
  const indegree = new Array(components.length).fill(0)
  for (let i = 0; i < n; i++) {
    for (const j of next[i]) {
      if (owner[i] !== owner[j] && !after[owner[i]].has(owner[j])) { after[owner[i]].add(owner[j]); indegree[owner[j]]++ }
    }
  }
  const key = components.map((c) => Math.min(...c))
  const ready = components.map((_, c) => c).filter((c) => indegree[c] === 0)
  const out: number[] = []
  while (ready.length) {
    ready.sort((a, b) => key[a] - key[b])
    const c = ready.shift()!
    out.push(...[...components[c]].sort((a, b) => {
      const da = depth(ps[a], viewer), db = depth(ps[b], viewer)
      return da !== db ? (da > db ? -1 : 1) : a - b
    }))
    for (const d of after[c]) { indegree[d]--; if (indegree[d] === 0) ready.push(d) }
  }
  return out.map((i) => ps[i])
}

// MARK: Projection, flat views

export interface Rect { x: number; y: number; w: number; h: number }
const maxX = (r: Rect) => r.x + r.w, maxY = (r: Rect) => r.y + r.h

const viewDirs: Partial<Record<ViewKind, Vec>> = { front: [0, 1, 0], back: [0, -1, 0], top: [0, 0, -1], right: [-1, 0, 0], left: [1, 0, 0] }

function uv(x: number, y: number, z: number, k: ViewKind): [number, number] {
  switch (k) {
    case 'front': return [x, z]
    case 'back': return [-x, z]
    case 'top': return [x, y]
    case 'right': return [y, z]
    case 'left': return [-y, z]
    default: return [0, 0]
  }
}

function rectIn(p: Part, k: ViewKind): Rect {
  const a = uv(low(p, 0), low(p, 1), low(p, 2), k), b = uv(high(p, 0), high(p, 1), high(p, 2), k)
  return { x: Math.min(a[0], b[0]), y: Math.min(a[1], b[1]), w: Math.abs(a[0] - b[0]), h: Math.abs(a[1] - b[1]) }
}

function union(a: Rect | undefined, b: Rect): Rect {
  if (!a) return b
  const x = Math.min(a.x, b.x), y = Math.min(a.y, b.y)
  return { x, y, w: Math.max(maxX(a), maxX(b)) - x, h: Math.max(maxY(a), maxY(b)) - y }
}

export function extent(parts: Part[], k: ViewKind = 'front'): Rect {
  return parts.map((p) => rectIn(p, k)).reduce<Rect | undefined>(union, undefined) ?? { x: 0, y: 0, w: 0, h: 0 }
}

function intersection(a: Rect, b: Rect): Rect | undefined {
  const x0 = Math.max(a.x, b.x), y0 = Math.max(a.y, b.y), x1 = Math.min(maxX(a), maxX(b)), y1 = Math.min(maxY(a), maxY(b))
  return x1 < x0 || y1 < y0 ? undefined : { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
}
const intersects = (a: Rect, b: Rect) => {
  const i = intersection(a, b)
  return i !== undefined && i.w > 0 && i.h > 0
}

function subtract(a: Rect, b: Rect): Rect[] {
  const i = intersection(a, b)
  if (!i || i.w <= epsilon || i.h <= epsilon) return [a]
  const r: Rect[] = []
  if (i.y - a.y > epsilon) r.push({ x: a.x, y: a.y, w: a.w, h: i.y - a.y })
  if (maxY(a) - maxY(i) > epsilon) r.push({ x: a.x, y: maxY(i), w: a.w, h: maxY(a) - maxY(i) })
  if (i.x - a.x > epsilon) r.push({ x: a.x, y: i.y, w: i.x - a.x, h: i.h })
  if (maxX(a) - maxX(i) > epsilon) r.push({ x: maxX(i), y: i.y, w: maxX(a) - maxX(i), h: i.h })
  return r
}

function visibleRects(parts: Part[], k: ViewKind): { id: string; rects: Rect[] }[] {
  const dir = viewDirs[k]
  if (!dir) throw new Error('unsupported view ' + k)
  const near = farToNear(parts, { t: 'direction', v: dir }).reverse()
  const occluders: Rect[] = []
  const out: { id: string; rects: Rect[] }[] = []
  for (const p of near) {
    const r = rectIn(p, k)
    let pieces = [r]
    for (const o of occluders) {
      if (!intersects(o, r)) continue
      pieces = pieces.flatMap((piece) => subtract(piece, o))
      if (!pieces.length) break
    }
    out.push({ id: p.id, rects: pieces })
    occluders.push(r)
  }
  return out
}

type Seg = [number, number, number, number]
function outline(pieces: Rect[]): Seg[] {
  const out: Seg[] = []
  pieces.forEach((p, i) => {
    const others = pieces.filter((_, k) => k !== i)
    const edges = [
      { fixed: p.y, from: p.x, to: maxX(p), horizontal: true, outside: (o: Rect) => maxY(o) },
      { fixed: maxY(p), from: p.x, to: maxX(p), horizontal: true, outside: (o: Rect) => o.y },
      { fixed: p.x, from: p.y, to: maxY(p), horizontal: false, outside: (o: Rect) => maxX(o) },
      { fixed: maxX(p), from: p.y, to: maxY(p), horizontal: false, outside: (o: Rect) => o.x },
    ]
    for (const edge of edges) {
      let free: [number, number][] = [[edge.from, edge.to]]
      for (const o of others) {
        if (Math.abs(edge.outside(o) - edge.fixed) > epsilon) continue
        const [lo, hi] = edge.horizontal ? [o.x, maxX(o)] : [o.y, maxY(o)]
        free = free.flatMap(([s0, s1]) => ([[s0, Math.min(s1, lo)], [Math.max(s0, hi), s1]] as [number, number][]).filter(([a, b]) => b - a > epsilon))
      }
      for (const [s0, s1] of free) out.push(edge.horizontal ? [s0, edge.fixed, s1, edge.fixed] : [edge.fixed, s0, edge.fixed, s1])
    }
  })
  return out
}

// MARK: Projection, iso faces

const shadowNormal = 6
export interface ViewSpec { kind: ViewKind; azimuth: number; elevation: number; distance?: number }
export const isoElevation = 35.264
interface Face { poly: [number, number][]; partID: string; normal: number }

function quads(p: Part): [Vec, Vec[]][] {
  const x0 = p.x, x1 = p.x + p.w, y0 = p.y, y1 = p.y + p.d, z0 = p.z, z1 = p.z + p.h
  return [
    [[0, -1, 0], [[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1]]],
    [[0, 1, 0], [[x1, y1, z0], [x0, y1, z0], [x0, y1, z1], [x1, y1, z1]]],
    [[-1, 0, 0], [[x0, y1, z0], [x0, y0, z0], [x0, y0, z1], [x0, y1, z1]]],
    [[1, 0, 0], [[x1, y0, z0], [x1, y1, z0], [x1, y1, z1], [x1, y0, z1]]],
    [[0, 0, -1], [[x0, y1, z0], [x1, y1, z0], [x1, y0, z0], [x0, y0, z0]]],
    [[0, 0, 1], [[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]]],
  ]
}

const hubCenter = (ps: Part[], axis: number) => (Math.min(...ps.map((p) => low(p, axis))) + Math.max(...ps.map((p) => high(p, axis)))) / 2

function clipNear(pts: Vec[], dist: number, near: number): Vec[] {
  const inside = (p: Vec) => p[2] + dist >= near
  const out: Vec[] = []
  pts.forEach((cur, i) => {
    const prev = pts[(i + pts.length - 1) % pts.length]
    if (inside(cur) !== inside(prev)) {
      const k = (near - dist - prev[2]) / (cur[2] - prev[2])
      out.push([prev[0] + k * (cur[0] - prev[0]), prev[1] + k * (cur[1] - prev[1]), near - dist])
    }
    if (inside(cur)) out.push(cur)
  })
  return out
}

function faces(ps: Part[], spec: ViewSpec, spread?: number): Face[] {
  const dist = spec.distance
  if (dist !== undefined && !(Number.isFinite(dist) && dist > 0)) throw new Error('invalid camera')
  if (!(Math.abs(spec.elevation) < 90) || (spec.kind === 'perspective' && dist === undefined)) throw new Error('invalid camera')
  const a = spec.azimuth * Math.PI / 180, e = spec.elevation * Math.PI / 180
  const c: Vec = [hubCenter(ps, 0), hubCenter(ps, 1), hubCenter(ps, 2)]
  const fwd: Vec = [Math.sin(a) * Math.cos(e), Math.cos(a) * Math.cos(e), -Math.sin(e)]
  const right: Vec = [Math.cos(a), -Math.sin(a), 0]
  const up: Vec = [Math.sin(a) * Math.sin(e), Math.cos(a) * Math.sin(e), Math.cos(e)]
  const cam = ([x, y, z]: Vec): Vec => {
    const dx = x - c[0], dy = y - c[1], dz = z - c[2]
    return [dx * right[0] + dy * right[1] + dz * right[2], dx * up[0] + dy * up[1] + dz * up[2], dx * fwd[0] + dy * fwd[1] + dz * fwd[2]]
  }
  const eye: Vec | undefined = dist === undefined ? undefined : [c[0] - fwd[0] * dist, c[1] - fwd[1] * dist, c[2] - fwd[2] * dist]
  const viewer: Viewer = eye ? { t: 'eye', v: eye } : { t: 'direction', v: fwd }
  const k = 1 / Math.cos(e)
  const project = (quad: Vec[]): [number, number][] => {
    if (dist === undefined) return quad.map(cam).map(([r, u]) => [r * k, u * k])
    return clipNear(quad.map(cam), dist, 1).map(([r, u, f]) => { const s = dist / (f + dist); return [r * s, u * s] })
  }
  const out: Face[] = []
  if (spread !== undefined && Number.isFinite(spread) && spread >= 0 && ps.length) {
    const floor = Math.min(...ps.map((p) => p.z))
    for (const p of [...ps].sort((x, y) => (x.id < y.id ? -1 : x.id > y.id ? 1 : 0))) {
      if (p.z > floor + epsilon) continue
      const x0 = p.x - spread, x1 = p.x + p.w + spread, y0 = p.y - spread, y1 = p.y + p.d + spread
      const poly = project([[x0, y0, floor], [x1, y0, floor], [x1, y1, floor], [x0, y1, floor]])
      if (poly.length >= 3) out.push({ poly, partID: p.id, normal: shadowNormal })
    }
  }
  for (const p of farToNear(ps, viewer)) {
    quads(p).forEach(([n, quad], index) => {
      const q0 = quad[0]
      const visible = eye
        ? n[0] * (eye[0] - q0[0]) + n[1] * (eye[1] - q0[1]) + n[2] * (eye[2] - q0[2]) > 1e-9
        : n[0] * fwd[0] + n[1] * fwd[1] + n[2] * fwd[2] < -1e-9
      if (!visible) return
      const poly = project(quad)
      if (poly.length >= 3) out.push({ poly, partID: p.id, normal: index })
    })
  }
  return out
}

// MARK: HexColor

function parseHex(hex: string): Vec | undefined {
  const digits = hex.startsWith('#') ? hex.slice(1) : hex
  if (!/^[0-9a-fA-F]{6}$/.test(digits)) return undefined
  const value = parseInt(digits, 16)
  return [((value >> 16) & 0xff) / 255, ((value >> 8) & 0xff) / 255, (value & 0xff) / 255]
}
const formatHex = ([r, g, b]: Vec) => '#' + [r, g, b].map((v) => Math.round(Math.min(1, Math.max(0, v)) * 255).toString(16).padStart(2, '0')).join('')
const scaleHex = (hex: string, factor: number) => { const c = parseHex(hex); return c ? formatHex([c[0] * factor, c[1] * factor, c[2] * factor]) : hex }
function mixHex(first: string, second: string, share: number) {
  const a = parseHex(first), b = parseHex(second)
  if (!a || !b) return second
  const t = Math.min(1, Math.max(0, share))
  return formatHex([a[0] * t + b[0] * (1 - t), a[1] * t + b[1] * (1 - t), a[2] * t + b[2] * (1 - t)])
}

// MARK: Dimensioner

interface Dimension { from: number; to: number; offsetPaper: number; text: string }
const tenth = (v: number) => Math.round(v * 10) / 10
function label(v: number): string {
  const t = Math.round(v * 10)
  return t % 10 === 0 ? String(t / 10) : `${Math.trunc(t / 10)},${Math.abs(t % 10)}`
}

function chain(edges: number[], fixed: number[], datum: number | undefined, n: number, minPaperLen: number, joint: number,
  baseOffset: number, step: number): Dimension[] {
  const tolerance = 0.5
  const raw = [...edges.map((value) => ({ value, fixed: false })), ...fixed.map((value) => ({ value, fixed: true }))]
  if (datum !== undefined) raw.push({ value: datum, fixed: true })
  raw.sort((a, b) => a.value - b.value)
  const clusters: { value: number; datum: boolean }[] = []
  let start = -Infinity
  for (const edge of raw) {
    const v = edge.value
    const isDatum = datum !== undefined && Math.abs(datum - v) <= tolerance
    if (v - start <= tolerance && clusters.length) {
      if (isDatum) clusters[clusters.length - 1] = { value: tenth(v), datum: true }
      if (edge.fixed) clusters[clusters.length - 1].datum = true
      continue
    }
    start = v
    clusters.push({ value: tenth(v), datum: isDatum || edge.fixed })
  }
  const groups: { low: number; high: number; datum: boolean }[] = []
  for (const c of clusters) {
    const last = groups[groups.length - 1]
    if (joint > 0 && last && c.value - last.high <= joint + tolerance) {
      last.high = c.value
      last.datum = last.datum || c.datum
    } else {
      groups.push({ low: c.value, high: c.value, datum: c.datum })
    }
  }
  if (groups.length <= 1) return []
  const minNatural = minPaperLen * n
  const kept = [groups[0]]
  for (const g of groups.slice(1, -1)) if (g.low - kept[kept.length - 1].high >= minNatural || g.datum) kept.push(g)
  const last = groups[groups.length - 1]
  while (kept.length > 1 && last.low - kept[kept.length - 1].high < minNatural && !kept[kept.length - 1].datum) kept.pop()
  kept.push(last)
  const out: Dimension[] = []
  for (let i = 0; i < kept.length - 1; i++) {
    out.push({ from: kept[i].high, to: kept[i + 1].low, offsetPaper: baseOffset, text: label(kept[i + 1].low - kept[i].high) })
  }
  if (kept.length > 2) {
    out.push({ from: kept[0].low, to: kept[kept.length - 1].high, offsetPaper: baseOffset + step, text: label(kept[kept.length - 1].high - kept[0].low) })
  }
  return out
}

// MARK: Composer

export type SheetItem =
  | { t: 'rect'; x: number; y: number; w: number; h: number; fill?: string; stroke?: string; width?: number; id?: string }
  | { t: 'line'; x1: number; y1: number; x2: number; y2: number; width: number; color: string }
  | { t: 'polygon'; points: [number, number][]; fill?: string; stroke?: string; width: number; id?: string }
  | { t: 'text'; text: string; x: number; y: number; size: number; anchor: 'start' | 'middle' | 'end'; weight: number; color: string
      rotation: number; tracking?: number; baseline?: 'top' }

export interface Cell { view: ViewKind; x: number; y: number; w: number; h: number; scale?: number; dims: boolean }

export interface Composed { items: SheetItem[]; scales: number[] }

/** Where a point of the kitchen's space falls on the paper in an iso cell, as `board` draws it; for handles laid over the picture. `undefined` when nothing is drawn. */
export function isoProjector(parts: Part[], packs: Packs, look: ViewSpec, style: IsoStyle, cell: Cell): ((point: [number, number, number]) => [number, number]) | undefined {
  const t = packs.template
  const spec = { ...look, kind: 'iso' as const, distance: undefined }
  const all = faces(parts, spec, style.shadow > 0 ? style.spread : undefined)
  const xs = all.flatMap((f) => f.poly.map((p) => p[0])), ys = all.flatMap((f) => f.poly.map((p) => p[1]))
  if (!xs.length) return undefined
  const room = { x: cell.x, y: cell.y + 2 * t.titleOffset, w: cell.w, h: cell.h - 2 * t.titleOffset }
  const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys)
  const sorted = (cell.scale ? [cell.scale] : t.isoScales).slice().sort((a, b) => a - b)
  const n = sorted.find((step) => (x1 - x0) / step <= room.w && (y1 - y0) / step <= room.h) ?? sorted[sorted.length - 1]
  const cx = room.x + room.w / 2, cy = room.y + room.h / 2, mx = (x0 + x1) / 2, my = (y0 + y1) / 2
  const a = spec.azimuth * Math.PI / 180, e = spec.elevation * Math.PI / 180
  const c: Vec = [hubCenter(parts, 0), hubCenter(parts, 1), hubCenter(parts, 2)]
  const right: Vec = [Math.cos(a), -Math.sin(a), 0]
  const up: Vec = [Math.sin(a) * Math.sin(e), Math.cos(a) * Math.sin(e), Math.cos(e)]
  const k = 1 / Math.cos(e)
  return ([x, y, z]) => {
    const dx = x - c[0], dy = y - c[1], dz = z - c[2]
    const r = (dx * right[0] + dy * right[1] + dz * right[2]) * k, u = (dx * up[0] + dy * up[1] + dz * up[2]) * k
    return [cx + (r - mx) / n, cy - (u - my) / n]
  }
}

/** Composer.board: draws every cell of a layout for one zone's parts. */
export function board(parts: Part[], packs: Packs, cells: Cell[], look: ViewSpec, style: IsoStyle): Composed {
  const items: SheetItem[] = [], scales: number[] = []
  for (const cell of cells) {
    if (cell.view === 'iso' || cell.view === 'perspective') {
      const t = packs.template
      const room = { x: cell.x, y: cell.y + 2 * t.titleOffset, w: cell.w, h: cell.h - 2 * t.titleOffset }
      scales.push(isoDraw(parts, packs, { ...look, kind: cell.view, distance: cell.view === 'perspective' ? look.distance : undefined }, style, room, [cell.x, cell.y + t.titleOffset], cell.scale ? [cell.scale] : t.isoScales, items))
    } else {
      scales.push(cellDraw(parts, packs, cell, items))
    }
  }
  return { items, scales }
}

function tints(packs: Packs) {
  return { ...packs.kitchen.tints, ...packs.ci.tints } as Record<string, string>
}

function cellDraw(parts: Part[], packs: Packs, cell: Cell, items: SheetItem[]): number {
  const t = packs.template
  const raw = extent(parts, cell.view)
  const e = cell.view === 'top' ? raw : union(raw, { x: raw.x, y: 0, w: raw.w, h: 0 })
  const sorted = (cell.scale ? [cell.scale] : t.scales).slice().sort((a, b) => a - b)
  const n = sorted.find((s) => e.w / s + 2 * t.band <= cell.w && e.h / s + 2 * t.band <= cell.h) ?? sorted[sorted.length - 1]
  const w = e.w / n + 2 * t.band, h = e.h / n + 2 * t.band
  view(parts, packs, cell.view, [cell.x + (cell.w - w) / 2, cell.y + (cell.h - h) / 2], e, n, cell.dims, items)
  return n
}

function view(parts: Part[], packs: Packs, k: ViewKind, o: [number, number], e: Rect, n: number, dims: boolean, items: SheetItem[]) {
  const { ci, template: t, kitchen } = packs
  const band = t.band
  const px = (u: number) => o[0] + band + (u - e.x) / n
  const py = (v: number) => o[1] + band + (maxY(e) - v) / n
  const tone = tints(packs)
  const material = new Map<string, string>()
  for (const p of parts) if (!material.has(p.id)) material.set(p.id, p.material)
  for (const entry of visibleRects(parts, k).reverse()) {
    const p = parts.find((q) => q.id === entry.id)
    if (entry.rects.length && p) {
      const r = rectIn(p, k)
      items.push({ t: 'rect', x: px(r.x), y: py(maxY(r)), w: r.w / n, h: r.h / n, fill: tone[material.get(p.id) ?? ''] || undefined, id: p.id })
    }
    for (const [x1, y1, x2, y2] of outline(entry.rects)) {
      items.push({ t: 'line', x1: px(x1), y1: py(y1), x2: px(x2), y2: py(y2), width: ci.lineEdge, color: ci.ink })
    }
  }
  items.push({ t: 'text', text: `${t.viewTitles[k] ?? ''}  1:${n}`, x: o[0] + band, y: o[1] + band - t.titleOffset,
    size: ci.textTitle, anchor: 'start', weight: ci.weightTitle, color: ci.ink, rotation: 0 })
  if (!dims) return
  const roles = (keys: string[]) => {
    const found = new Set(keys.map((key) => kitchen.roles[key]).filter((r): r is string => r !== undefined))
    return found.size ? found : undefined
  }
  const widthRoles = roles(packs.widthChain), heightRoles = roles(packs.heightChain), loose = roles(['front'])
  const joint = Math.max(kitchen.front.edge, kitchen.front.gap)
  const split = (chosenRoles: Set<string> | undefined, edges: (r: Rect) => number[]) => {
    const chosen = chosenRoles ? parts.filter((p) => chosenRoles.has(p.role ?? '')) : parts
    const ps = chosen.length ? chosen : parts
    return {
      free: ps.filter((p) => !loose || loose.has(p.role ?? '')).flatMap((p) => edges(rectIn(p, k))),
      fixed: ps.filter((p) => loose && !loose.has(p.role ?? '')).flatMap((p) => edges(rectIn(p, k))),
    }
  }
  const us = split(widthRoles, (r) => [r.x, maxX(r)])
  const vs = split(k === 'top' ? widthRoles : heightRoles, (r) => [r.y, maxY(r)])
  const horizontal = chain(us.free, us.fixed, undefined, n, t.minPaperLength, joint, t.chainOffset, t.chainStep)
  const vertical = chain(vs.free, vs.fixed, k === 'top' ? undefined : 0, n, t.minPaperLength, joint, t.chainOffset, t.chainStep)
  const bottom = py(e.y), left = px(e.x)
  for (const d of horizontal) {
    const y = bottom + d.offsetPaper, a = px(d.from), b = px(d.to)
    dimension(packs, [a, y], [b, y], [a, bottom + t.extensionGap], [b, bottom + t.extensionGap], d.text, 0, items)
  }
  for (const d of vertical) {
    const x = left - d.offsetPaper, a = py(d.from), b = py(d.to)
    dimension(packs, [x, a], [x, b], [left - t.extensionGap, a], [left - t.extensionGap, b], d.text, -90, items)
  }
}

type P = [number, number]
function dimension(packs: Packs, a: P, b: P, ea: P, eb: P, text: string, rotation: number, items: SheetItem[]) {
  const { ci, template: t } = packs
  const line = (p: P, q: P, width: number, color: string) => items.push({ t: 'line', x1: p[0], y1: p[1], x2: q[0], y2: q[1], width, color })
  const vertical = rotation !== 0
  const d = t.dim
  if (d) {
    const ink = ci.colorDimension
    const length = Math.hypot(b[0] - a[0], b[1] - a[1])
    const u: P = length > 0 ? [(b[0] - a[0]) / length, (b[1] - a[1]) / length] : [1, 0]
    line([a[0] - u[0] * d.stub, a[1] - u[1] * d.stub], [b[0] + u[0] * d.stub, b[1] + u[1] * d.stub], ci.lineDimension, ink)
    const half = d.tick / (2 * Math.SQRT2)
    for (const [end, ext] of [[a, ea], [b, eb]] as [P, P][]) {
      line(ext, vertical ? [end[0] - d.overrun, end[1]] : [end[0], end[1] + d.overrun], ci.lineExtension, ink)
      line([end[0] - half, end[1] + half], [end[0] + half, end[1] - half], ci.lineTick, ink)
    }
    const mid: P = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]
    const at = vertical ? [mid[0] - d.text, mid[1]] : [mid[0], mid[1] - d.text]
    items.push({ t: 'text', text, x: at[0], y: at[1], size: ci.textDimension, anchor: 'middle', weight: 400, color: ink, rotation })
    return
  }
  const tk = t.tick
  line(a, b, ci.lineDimension, ci.ink)
  for (const [end, ext] of [[a, ea], [b, eb]] as [P, P][]) {
    line(ext, vertical ? [end[0] - tk, end[1]] : [end[0], end[1] + tk], ci.lineExtension, ci.ink)
    line([end[0] - tk / 2, end[1] + tk / 2], [end[0] + tk / 2, end[1] - tk / 2], ci.lineTick, ci.ink)
  }
  const mid: P = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]
  const at = vertical ? [mid[0] - tk / 2, mid[1]] : [mid[0], mid[1] - tk / 2]
  items.push({ t: 'text', text, x: at[0], y: at[1], size: ci.textDimension, anchor: 'middle', weight: 400, color: ci.ink, rotation })
}

function isoDraw(parts: Part[], packs: Packs, spec: ViewSpec, s: IsoStyle, room: Rect, title: P, scales: number[], items: SheetItem[]): number {
  const { ci, template: t } = packs
  const all = faces(parts, spec, s.shadow > 0 ? s.spread : undefined)
  const xs = all.flatMap((f) => f.poly.map((p) => p[0])), ys = all.flatMap((f) => f.poly.map((p) => p[1]))
  if (!xs.length) throw new Error('empty')
  const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys)
  const sorted = scales.slice().sort((a, b) => a - b)
  const n = sorted.find((step) => (x1 - x0) / step <= room.w && (y1 - y0) / step <= room.h) ?? sorted[sorted.length - 1]
  const cx = room.x + room.w / 2, cy = room.y + room.h / 2, mx = (x0 + x1) / 2, my = (y0 + y1) / 2
  const tone = tints(packs)
  const material = new Map<string, string>()
  for (const p of parts) if (!material.has(p.id)) material.set(p.id, p.material)
  const paper = (f: Face): [number, number][] => f.poly.map(([x, y]) => [cx + (x - mx) / n, cy - (y - my) / n])
  const shadows = all.filter((f) => f.normal === shadowNormal), solids = all.filter((f) => f.normal !== shadowNormal)
  for (const f of shadows) items.push({ t: 'polygon', points: paper(f), fill: mixHex(ci.ink, ci.paper, s.shadow), width: 0 })
  if (s.outline > 0) for (const f of solids) items.push({ t: 'polygon', points: paper(f), fill: ci.ink, stroke: ci.ink, width: 2 * s.outline })
  for (const f of solids) {
    const face = f.normal === 5 ? 0 : f.normal === 2 || f.normal === 3 ? 1 : 2
    const shade = [s.top, s.side, s.front][face]
    let fill: string | undefined
    if (s.accent && f.partID === s.accent) fill = scaleHex(s.accentColor ?? ci.accent, shade)
    else if (s.faces && s.faces.length === 3) fill = s.faces[face]
    else { const base = tone[material.get(f.partID) ?? '']; fill = base ? scaleHex(base, shade) : undefined }
    items.push({ t: 'polygon', points: paper(f), fill, stroke: ci.ink, width: s.edge, id: f.partID })
  }
  const pattern = t.titles[spec.kind === 'perspective' ? 'perspective' : 'iso'] ?? ''
  const text = pattern.replace('{az}', spec.azimuth.toFixed(0)).replace('{el}', spec.elevation.toFixed(3)) + (spec.distance === undefined ? `   1:${n}` : '')
  items.push({ t: 'text', text, x: title[0], y: title[1], size: ci.textTitle, anchor: 'start', weight: ci.weightTitle, color: ci.ink, rotation: 0 })
  return n
}

/** Paper size in mm of a front view at 1:`scale` with its band and dimension chains. */
export function frontWorld(parts: Part[], packs: Packs, scale: number): { w: number; h: number } {
  const e = extent(parts, 'front')
  const t = packs.template
  const frame = 2 * t.band + 2 * t.chainOffset + 2 * t.chainStep
  return { w: Math.max(e.w, 0) / scale + frame, h: (Math.max(e.h, 0) + Math.max(0, e.y)) / scale + frame }
}

function boundsOf(items: SheetItem[]): Rect | undefined {
  const xs: number[] = [], ys: number[] = []
  for (const item of items) {
    switch (item.t) {
      case 'rect': xs.push(item.x, item.x + item.w); ys.push(item.y, item.y + item.h); break
      case 'line': xs.push(item.x1, item.x2); ys.push(item.y1, item.y2); break
      case 'polygon': item.points.forEach(([x, y]) => { xs.push(x); ys.push(y) }); break
      case 'text': {
        const width = item.text.length * item.size * 0.55
        const x0 = item.anchor === 'middle' ? item.x - width / 2 : item.anchor === 'end' ? item.x - width : item.x
        xs.push(x0, x0 + width); ys.push(item.y - item.size, item.y)
      }
    }
  }
  if (!xs.length) return undefined
  const x = Math.min(...xs), y = Math.min(...ys)
  return { x, y, w: Math.max(...xs) - x, h: Math.max(...ys) - y }
}

/** The drawing on its own paper card: the title moves above the drawing and the card is cut to fit it. */
export function onPaper(items: SheetItem[], packs: Packs, margin = 6): { items: SheetItem[]; world: Rect } {
  const title = packs.ci.textTitle
  const heads = items.filter((i) => i.t === 'text' && i.size === title)
  const body = items.filter((i) => !heads.includes(i))
  const drawing = boundsOf(body) ?? { x: 0, y: 0, w: 1, h: 1 }
  const moved = heads.map((i) => ({ ...i, x: drawing.x, y: drawing.y - title * 0.8 }))
  const all = boundsOf([...body, ...moved]) ?? drawing
  const world = { x: all.x - margin, y: all.y - margin, w: all.w + 2 * margin, h: all.h + 2 * margin }
  return { items: [{ t: 'rect', ...world, fill: packs.ci.paper }, ...body, ...moved], world }
}
