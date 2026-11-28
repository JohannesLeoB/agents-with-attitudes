// Port of Order, Projection.visibleRects, Composer.view/outline/dimension and Dimensioner for the front view.
import type { Part } from './model'
import type { Packs } from './setup'

const epsilon = 1e-6
const viewDir: [number, number, number] = [0, 1, 0]

const low = (p: Part, axis: number) => (axis === 0 ? p.x : axis === 1 ? p.y : p.z)
const high = (p: Part, axis: number) => (axis === 0 ? p.x + p.w : axis === 1 ? p.y + p.d : p.z + p.h)
const center = (p: Part, axis: number) => (low(p, axis) + high(p, axis)) / 2
const depth = (p: Part) => center(p, 0) * viewDir[0] + center(p, 1) * viewDir[1] + center(p, 2) * viewDir[2]
const before = (a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0)

function compare(a: Part, b: Part): number {
  let bNearer = false, aNearer = false, apart = false
  for (let axis = 0; axis < 3; axis++) {
    const side = -viewDir[axis]
    if (high(a, axis) <= low(b, axis) + epsilon) {
      apart = true
      if (side > 0) bNearer = true; else if (side < 0) aNearer = true
    }
    if (high(b, axis) <= low(a, axis) + epsilon) {
      apart = true
      if (side > 0) aNearer = true; else if (side < 0) bNearer = true
    }
  }
  if (!apart) {
    const da = depth(a), db = depth(b)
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

function farToNear(parts: Part[]): Part[] {
  const ps = [...parts].sort((a, b) => before(a.id, b.id))
  const n = ps.length
  const next: number[][] = Array.from({ length: n }, () => [])
  for (let i = 0; i < n; i++) {
    for (let j = i + 1; j < n; j++) {
      const c = compare(ps[i], ps[j])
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
  let ready = components.map((_, c) => c).filter((c) => indegree[c] === 0)
  const out: number[] = []
  while (ready.length) {
    ready.sort((a, b) => key[a] - key[b])
    const c = ready.shift()!
    out.push(...[...components[c]].sort((a, b) => {
      const da = depth(ps[a]), db = depth(ps[b])
      return da !== db ? (da > db ? -1 : 1) : a - b
    }))
    for (const d of after[c]) { indegree[d]--; if (indegree[d] === 0) ready.push(d) }
  }
  return out.map((i) => ps[i])
}

export interface Rect { x: number; y: number; w: number; h: number }
const rectOf = (p: Part): Rect => ({ x: p.x, y: p.z, w: p.w, h: p.h })
const maxX = (r: Rect) => r.x + r.w, maxY = (r: Rect) => r.y + r.h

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

function visibleRects(parts: Part[]): { id: string; rects: Rect[] }[] {
  const near = farToNear(parts).reverse()
  const occluders: Rect[] = []
  const out: { id: string; rects: Rect[] }[] = []
  for (const p of near) {
    const r = rectOf(p)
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

export type SheetItem =
  | { t: 'rect'; x: number; y: number; w: number; h: number; fill?: string; id: string }
  | { t: 'line'; x1: number; y1: number; x2: number; y2: number; width: number; color: string }
  | { t: 'text'; text: string; x: number; y: number; size: number; anchor: 'start' | 'middle'; weight: number; color: string; rotation: number }

export function extent(parts: Part[]): Rect {
  const xs = parts.flatMap((p) => [p.x, p.x + p.w]), zs = parts.flatMap((p) => [p.z, p.z + p.h])
  const x = Math.min(...xs), y = Math.min(...zs)
  return { x, y, w: Math.max(...xs) - x, h: Math.max(...zs) - y }
}

// Composer.cellDraw + view(.front) with dimensions; cell is the front cell on paper (mm), n the scale.
export function frontView(parts: Part[], packs: Packs, cell: Rect, n: number): SheetItem[] {
  const { ci, template: t, kitchen } = packs
  const raw = extent(parts)
  const top = Math.max(maxY(raw), 0), bottom0 = Math.min(raw.y, 0)
  const e: Rect = { x: raw.x, y: bottom0, w: raw.w, h: top - bottom0 }
  const band = t.band
  const o = { x: cell.x + (cell.w - (e.w / n + 2 * band)) / 2, y: cell.y + (cell.h - (e.h / n + 2 * band)) / 2 }
  const px = (u: number) => o.x + band + (u - e.x) / n
  const py = (v: number) => o.y + band + (maxY(e) - v) / n
  const tints: Record<string, string> = { ...kitchen.tints, ...ci.tints }
  const material = new Map<string, string>()
  for (const p of parts) if (!material.has(p.id)) material.set(p.id, p.material)
  const items: SheetItem[] = []
  for (const entry of visibleRects(parts).reverse()) {
    const p = parts.find((q) => q.id === entry.id)
    if (entry.rects.length && p) {
      const r = rectOf(p)
      items.push({ t: 'rect', x: px(r.x), y: py(maxY(r)), w: r.w / n, h: r.h / n, fill: tints[material.get(p.id) ?? ''] || undefined, id: p.id })
    }
    for (const [x1, y1, x2, y2] of outline(entry.rects)) {
      items.push({ t: 'line', x1: px(x1), y1: py(y1), x2: px(x2), y2: py(y2), width: ci.lineEdge, color: ci.ink })
    }
  }
  items.push({ t: 'text', text: `${t.viewTitles['front'] ?? ''}  1:${n}`, x: o.x + band, y: o.y + band - t.titleOffset,
    size: ci.textTitle, anchor: 'start', weight: ci.weightTitle, color: ci.ink, rotation: 0 })
  const roles = (keys: string[]) => {
    const found = new Set(keys.map((k) => kitchen.roles[k]).filter((r): r is string => r !== undefined))
    return found.size ? found : undefined
  }
  const widthRoles = roles(packs.widthChain), heightRoles = roles(packs.heightChain), loose = roles(['front'])
  const joint = Math.max(kitchen.front.edge, kitchen.front.gap)
  const split = (chosenRoles: Set<string> | undefined, edges: (r: Rect) => number[]) => {
    const chosen = chosenRoles ? parts.filter((p) => chosenRoles.has(p.role ?? '')) : parts
    const ps = chosen.length ? chosen : parts
    return {
      free: ps.filter((p) => !loose || loose.has(p.role ?? '')).flatMap((p) => edges(rectOf(p))),
      fixed: ps.filter((p) => loose && !loose.has(p.role ?? '')).flatMap((p) => edges(rectOf(p))),
    }
  }
  const us = split(widthRoles, (r) => [r.x, maxX(r)])
  const vs = split(heightRoles, (r) => [r.y, maxY(r)])
  const horizontal = chain(us.free, us.fixed, undefined, n, t.minPaperLength, joint, t.chainOffset, t.chainStep)
  const vertical = chain(vs.free, vs.fixed, 0, n, t.minPaperLength, joint, t.chainOffset, t.chainStep)
  const bottom = py(e.y), left = px(e.x)
  const dimension = (a: [number, number], b: [number, number], ea: [number, number], eb: [number, number], text: string, rotation: number) => {
    const tk = t.tick
    items.push({ t: 'line', x1: a[0], y1: a[1], x2: b[0], y2: b[1], width: ci.lineDimension, color: ci.ink })
    const vertical = rotation !== 0
    for (const [end, ext] of [[a, ea], [b, eb]] as [[number, number], [number, number]][]) {
      const over: [number, number] = vertical ? [end[0] - tk, end[1]] : [end[0], end[1] + tk]
      items.push({ t: 'line', x1: ext[0], y1: ext[1], x2: over[0], y2: over[1], width: ci.lineExtension, color: ci.ink })
      items.push({ t: 'line', x1: end[0] - tk / 2, y1: end[1] + tk / 2, x2: end[0] + tk / 2, y2: end[1] - tk / 2, width: ci.lineTick, color: ci.ink })
    }
    const mid = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]
    const at = vertical ? [mid[0] - tk / 2, mid[1]] : [mid[0], mid[1] - tk / 2]
    items.push({ t: 'text', text, x: at[0], y: at[1], size: ci.textDimension, anchor: 'middle', weight: 400, color: ci.ink, rotation })
  }
  for (const d of horizontal) {
    const y = bottom + d.offsetPaper, a = px(d.from), b = px(d.to)
    dimension([a, y], [b, y], [a, bottom + t.extensionGap], [b, bottom + t.extensionGap], d.text, 0)
  }
  for (const d of vertical) {
    const x = left - d.offsetPaper, a = py(d.from), b = py(d.to)
    dimension([x, a], [x, b], [left - t.extensionGap, a], [left - t.extensionGap, b], d.text, -90)
  }
  return items
}

// PlanEngine.rowSize + drawingScale for the front cell of the first layout.
export function rowSize(packs: Packs, rows: number) {
  const s = packs.sheet
  const count = Math.max(rows, 1)
  const drawingWidth = s.width - s.margin * 2 - s.column - s.gap * 2
  const drawingHeight = s.height - s.margin * 2 - s.gap * 2
  return { width: Math.max(drawingWidth, 0), height: Math.max((drawingHeight - s.gap * (count * 2 - 1)) / count, 0) }
}

export function drawingScale(extents: Rect[], packs: Packs, size: { width: number; height: number }): number | undefined {
  const t = packs.template
  const room = { width: size.width * packs.frontCell.width - 2 * t.band, height: size.height * packs.frontCell.height - 2 * t.band }
  const steps = t.scales.filter((s) => s > 0).sort((a, b) => a - b)
  return steps.find((step) => extents.every((e) => e.w / step <= room.width && e.h / step <= room.height)) ?? steps[steps.length - 1]
}
