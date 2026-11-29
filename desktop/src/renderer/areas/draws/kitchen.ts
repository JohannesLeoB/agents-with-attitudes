// Port of Logic/Kitchen.swift (parts only; door and drawer motion units are left out of the prototype).
import {
  DrawsError, resolve, standardStart, type Cabinet, type CabinetMount, type Front, type HingeSide, type KindSetup,
  type KitchenRun, type KitchenSetup, type KitchenSpec, type Part, type Resolved,
} from './model'

/** A size that cannot be built; `code` names why, the caller words it for the user. */
export class SizeError extends DrawsError {
  constructor(readonly code: 'tooSmall') { super(code) }
}

export interface Kitchen { parts: Part[]; materials: string[] }

interface Frame { ox: number; oy: number; turn: number }
const cosOf = (f: Frame) => [1, 0, -1, 0][f.turn / 90]
const sinOf = (f: Frame) => [0, 1, 0, -1][f.turn / 90]
const point = (f: Frame, u: number, v: number) => ({ x: f.ox + u * cosOf(f) - v * sinOf(f), y: f.oy + u * sinOf(f) + v * cosOf(f) })

interface Slot { index: number; cab: Cabinet; kind: KindSetup; u0: number; u1: number; h: number; d: number; z0: number }
const slotWidth = (s: Slot) => s.u1 - s.u0
const isCorner = (s: Slot) => s.kind.cornerDepths !== undefined

interface Leaf { front: Front; side: HingeSide; height: number; top: number; index: number }

export function make(f: string): Front | undefined {
  if (['door', 'drawers', 'appliance', 'open', 'glass'].includes(f)) return { type: f as Front['type'] }
  if (['oven', 'dishwasher', 'fridge', 'hob', 'sink'].includes(f)) return { type: 'appliance', appliance: f as Front['appliance'] }
  return undefined
}

function size(value: number | undefined, fallback: number, id: string, field: string): number {
  const v = value ?? fallback
  if (!Number.isFinite(v) || v <= 0) throw new DrawsError(`${id}: ${field}`)
  return v
}

// Swift's String(format: "%g") for the corner depth table key.
const g = (w: number) => String(Number(w.toPrecision(6)))

/** The one chain for a cabinet's size: its own value, else the variant's carcass height for cabinets under a worktop, else the pack's kind. */
export function cabinetSize(cab: Cabinet, kind: KindSetup, width: number, carcass?: number): { h: number; d: number } {
  const table = kind.cornerDepths?.[g(width)]
  return { h: cab.height ?? (kind.worktop === true && carcass !== undefined ? carcass : kind.height), d: cab.depth ?? table ?? kind.depth }
}

/** The most shelves that fit: every opening keeps at least the pack's smallest drawer height. */
export function shelfLimit(height: number, pack: KitchenSetup): number {
  const gap = pack.drawer.min
  return Math.max(0, Math.floor((height - 2 * pack.panel) / (pack.panel + gap)))
}

const frontsOf = (cab: Cabinet, pack: KitchenSetup): Front[] => {
  const fallback = make(pack.kinds[cab.kind]?.front ?? '')
  return cab.fronts ?? (fallback ? [fallback] : [])
}

const isInlay = (fr: Front, pack: KitchenSetup) => fr.type === 'appliance' && !!fr.appliance && pack.appliance[fr.appliance]?.inlay !== undefined

/** Fronts that are appliances built in from above (sink, hob) apart from the fronts that close the cabinet. */
const splitInlays = (fronts: Front[], pack: KitchenSetup) => ({ inlays: fronts.filter((f) => isInlay(f, pack)), rest: fronts.filter((f) => !isInlay(f, pack)) })

const hasInlay = (cab: Cabinet, pack: KitchenSetup) => splitInlays(frontsOf(cab, pack), pack).inlays.length > 0

/** Shelves a hollow cabinet gets when none is stored: the pack's spacing, none under a sink or hob. */
export function defaultShelves(cab: Cabinet, height: number, pack: KitchenSetup): number {
  if (hasInlay(cab, pack) || !(pack.shelf > 0)) return 0
  return Math.min(shelfLimit(height, pack), Math.max(0, Math.trunc(height / pack.shelf) - 1))
}

/** The one shelf rule: the stored count, else the default for the height, never above the limit. Generator and lists both use it. */
const shelvesAt = (cab: Cabinet, height: number, pack: KitchenSetup) =>
  Math.min(Math.max(0, Math.trunc(cab.shelves ?? defaultShelves(cab, height, pack))), shelfLimit(height, pack))

/** The shelf count of a cabinet as the generator builds it. */
export function shelvesFor(cab: Cabinet, pack: KitchenSetup, carcass?: number): number {
  const kind = pack.kinds[cab.kind]
  if (!kind) return 0
  return shelvesAt(cab, cabinetSize(cab, kind, cab.width ?? kind.width, carcass).h, pack)
}

/** A cabinet an appliance fills completely (dishwasher, fridge): in the carcass view it shows as the appliance opening. */
export function isOpening(cab: Cabinet, pack: KitchenSetup): boolean {
  const stack = splitInlays(frontsOf(cab, pack), pack).rest
  return stack.length > 0 && stack.every((fr) => fr.type === 'appliance')
}

function layout(run: KitchenRun, index: number, pack: KitchenSetup, carcass?: number): Slot[] {
  const slots: Slot[] = []
  let floor = 0, wall = 0
  const hang = pack.heights.plinth + pack.heights.cabinet + pack.heights.worktop + pack.wallGap
  run.items.forEach((cab, n) => {
    const id = `r${index}c${n}`
    const kind = pack.kinds[cab.kind]
    if (!kind) throw new DrawsError(`${id}: unknown ${cab.kind}`)
    let host: Slot | undefined
    if (kind.mount === 'stack') {
      const previous = slots[slots.length - 1]
      if (!previous || previous.kind.carries !== true) throw new DrawsError(`${id}: host`)
      host = previous
    }
    const w = size(cab.width, host ? slotWidth(host) : kind.width, id, 'width')
    const own = cabinetSize(cab, kind, w, carcass)
    const h = size(own.h, kind.height, id, 'height')
    const d = size(own.d, kind.depth, id, 'depth')
    const z0 = kind.mount === 'wall' ? hang : kind.mount === 'stack' ? (host?.z0 ?? 0) + (host?.h ?? 0) : pack.heights.plinth
    let u0: number
    if (host) {
      u0 = host.u0
    } else if (kind.mount === 'wall') {
      let start = wall
      for (;;) {
        const block = slots.find((s) => s.kind.mount !== 'wall' && s.z0 + s.h > z0 && s.u0 < start + w && s.u1 > start)
        if (!block) break
        start = block.u1
      }
      u0 = start
      wall = start + w
    } else {
      u0 = floor
      floor += w
    }
    slots.push({ index: n, cab, kind, u0, u1: u0 + w, h, d, z0 })
  })
  return slots
}

/** `construct`: the carcass of every cabinet as real parts (sides, bottom, top, back, shelves), without fronts, worktop or appliances. */
export interface GenerateOptions { construct?: boolean }

export function generate(spec: KitchenSpec, setup: KitchenSetup, options: GenerateOptions = {}): Kitchen {
  const pack: KitchenSetup = spec.heights ? { ...setup, heights: { ...setup.heights, ...Object.fromEntries(Object.entries(spec.heights).filter(([, v]) => v !== undefined)) } } : setup
  const runs = spec.runs
  if (!runs.length || runs.some((r) => !r.items.length)) throw new DrawsError('empty')
  const prefix = spec.prefix ?? ''
  const ft = pack.front.thickness
  const base = pack.kinds['base']
  if (!base) throw new DrawsError('pack: base')
  const wallLine = ft + base.depth
  const out: Kitchen = { parts: [], materials: [] }
  const frames: Frame[] = [], layouts: Slot[][] = []
  runs.forEach((run, i) => {
    let turn = run.turn ?? 0
    let origin = run.origin
    if (!origin) {
      const last = layouts[i - 1]?.[layouts[i - 1].length - 1]
      if (!(i > 0 && last && isCorner(last))) throw new DrawsError(`join ${i}`)
      origin = point(frames[i - 1], last.u1 - wallLine, wallLine - last.d - ft)
      turn = (frames[i - 1].turn + 270) % 360
    }
    if (![0, 90, 180, 270].includes(turn)) throw new DrawsError(`turn ${turn}`)
    frames.push({ ox: origin.x, oy: origin.y, turn })
    layouts.push(layout(run, i, pack, spec.heights?.cabinet))
  })
  const used = new Set<string>()
  layouts.forEach((slots, i) => emit(slots, i, runs[i].origin === undefined, frames[i], spec, pack, prefix, wallLine, out, used, options.construct === true))
  out.materials = [...used].sort()
  return out
}

function leaves(slot: Slot, id: string, stack: Front[], pack: KitchenSetup): Leaf[] {
  const { edge, gap } = pack.front
  const blocks = stack.map((f) => {
    let weights = [1]
    if (f.type === 'drawers') {
      const names = f.drawers ?? pack.drawer.counts[String(f.count ?? 1)] ?? []
      if (!names.length) throw new DrawsError(`${id}: no drawers`)
      weights = names.map((name) => {
        const share = pack.drawer.split[name]
        if (!(share > 0)) throw new DrawsError(`${id}: unknown ${name}`)
        return share
      })
    }
    let span = f.height
    if (span === undefined && f.type === 'appliance' && f.appliance) {
      const own = pack.appliance[f.appliance]
      if (own && own.height > 0) span = own.height
    }
    if (span !== undefined && !(Number.isFinite(span) && span > 0)) throw new DrawsError(`${id}: front size`)
    return { front: f, weights, span }
  })
  const fixed = blocks.reduce((sum, b) => sum + (b.span ?? 0), 0)
  const flex = blocks.filter((b) => b.span === undefined).length
  if (fixed > slot.h + 0.5) throw new DrawsError(`${id}: fronts too tall`)
  const share = flex === 0 ? 0 : (slot.h - fixed) / flex
  if (flex !== 0 && !(share > 0)) throw new DrawsError(`${id}: no height left`)
  const count = blocks.reduce((sum, b) => sum + b.weights.length, 0)
  let cursor = slot.z0 + slot.h
  let index = 0
  const out: Leaf[] = []
  for (const block of blocks) {
    const span = block.span ?? share
    const total = block.weights.reduce((a, b) => a + b, 0)
    for (const weight of block.weights) {
      const nominal = (span * weight) / total
      const top = cursor - (index === 0 ? edge : gap / 2)
      const bottom = cursor - nominal + (index === count - 1 ? edge : gap / 2)
      const height = top - bottom
      const least = block.front.type === 'drawers' ? pack.drawer.min : 0
      if (!(height > least)) throw new DrawsError(`${id}: front ${index} too low`)
      const side = block.front.side ?? (slotWidth(slot) >= pack.door.pairFrom ? 'pair' : pack.door.side)
      out.push({ front: block.front, side, height, top, index })
      cursor -= nominal
      index++
    }
  }
  return out
}

type BoxFn = (id: string, name: string, material: string, role: string, group: string,
  u0: number, u1: number, v0: number, v1: number, z0: number, z1: number) => Part

function emit(slots: Slot[], run: number, joined: boolean, f: Frame, spec: KitchenSpec, pack: KitchenSetup, prefix: string,
  V: number, out: Kitchen, used: Set<string>, construct: boolean) {
  const ft = pack.front.thickness
  const h = pack.heights
  const tag = (mount: CabinetMount) => (pack.groups[mount] ?? mount) + (run === 0 ? '' : `_${run}`)
  const box: BoxFn = (id, name, material, role, group, u0, u1, v0, v1, z0, z1) => {
    used.add(material)
    const a = point(f, u0, v0), b = point(f, u1, v1)
    return { id: prefix + id, name, material, x: Math.min(a.x, b.x), y: Math.min(a.y, b.y), z: z0,
      w: Math.abs(a.x - b.x), d: Math.abs(a.y - b.y), h: z1 - z0, role, group }
  }
  const cm = (w: number) => String(Math.round(w / 10))
  const live = slots.filter((s) => spec.wall || s.kind.mount === 'floor')
  for (const slot of live) {
    const id = `r${run}c${slot.index}`
    const cab = slot.cab
    const group = tag(slot.kind.mount)
    const vb = V - slot.d, vf = vb - ft
    const z1 = slot.z0 + slot.h
    const res = resolve(spec, cab, pack)
    const fallback = make(slot.kind.front)
    const split = splitInlays(cab.fronts ?? (fallback ? [fallback] : []), pack)
    const inlays = construct ? [] : split.inlays
    const stack = split.rest
    const opening = construct && isOpening(cab, pack)
    const hollow = (construct && !opening) || (slot.kind.front === 'none' && cab.fronts === undefined) || (stack.length > 0 && stack.every((fr) => fr.type === 'open'))
    const title = slot.kind.name + ' ' + cm(slotWidth(slot))
    if (hollow) {
      const p = pack.panel
      const role = pack.roles['carcass'] ?? ''
      const w = (k: string) => pack.words[k] ?? ''
      const c = construct ? pack.construction ?? {} : {}
      const groove = c.grooveOffset ?? 0, reach = c.backAllowance ?? 0, play = c.shelfPlay ?? 0, setback = c.shelfSetback ?? 0
      const rear = V - groove - pack.back
      if (construct && (slotWidth(slot) <= 2 * p || slot.h <= 2 * p || rear <= vb)) throw new SizeError('tooSmall')
      out.parts.push(
        box(id + 'p0', w('side'), res.cabinet, role, group, slot.u0, slot.u0 + p, vb, V, slot.z0, z1),
        box(id + 'p1', w('side'), res.cabinet, role, group, slot.u1 - p, slot.u1, vb, V, slot.z0, z1),
        box(id + 'p2', w('bottom'), res.cabinet, role, group, slot.u0 + p, slot.u1 - p, vb, rear, slot.z0, slot.z0 + p),
        box(id + 'p3', w('top'), res.cabinet, role, group, slot.u0 + p, slot.u1 - p, vb, rear, z1 - p, z1),
        box(id + 'p4', w('back'), res.cabinet, role, group, slot.u0 + p - reach, slot.u1 - p + reach, rear, rear + pack.back, slot.z0 + p - reach, z1 - p + reach),
      )
      const shelves = shelvesAt(cab, slot.h, pack)
      for (let k = 0; k < shelves; k++) {
        const z = slot.z0 + (slot.h * (k + 1)) / (shelves + 1) - p / 2
        out.parts.push({ ...box(id + `s${k}`, w('shelf'), res.cabinet, role, group, slot.u0 + p + play, slot.u1 - p - play, vb + setback, rear, z, z + p), kind: 'shelf' })
      }
    } else {
      out.parts.push(box(id, title, res.cabinet, pack.roles['carcass'] ?? '', group, slot.u0, slot.u1, vb, V, slot.z0, z1))
    }
    for (const leaf of leaves(slot, id, construct && !opening ? [] : stack, pack)) {
      if (leaf.front.type === 'open') continue
      front(leaf, slot, id, leaf.front.material ?? res.front, group, vf, pack, res, box, out)
    }
    inlays.forEach((inlay, k) => {
      const own = inlay.appliance ? pack.appliance[inlay.appliance] : undefined
      const spot = own?.inlay
      if (!own || !spot) return
      if (spot.w > slotWidth(slot) || vf + spot.fromFront + spot.d > V) throw new DrawsError(`${id}: ${own.name} does not fit`)
      const top = z1 + (spec.worktop && slot.kind.worktop === true ? h.worktop : 0)
      const mid = (slot.u0 + slot.u1) / 2
      out.parts.push(box(id + `i${k}`, own.name, own.material, pack.roles['inlay'] ?? '', group, mid - spot.w / 2, mid + spot.w / 2,
        vf + spot.fromFront, vf + spot.fromFront + spot.d, top, top + spot.h))
    })
  }
  let worktops = 0, plinths = 0
  let group: Slot[] = []
  const firstFloor = slots.find((s) => s.kind.mount === 'floor')
  const lastFloor = [...slots].reverse().find((s) => s.kind.mount === 'floor')
  const close = () => {
    const first = group[0], last = group[group.length - 1]
    if (!first || !last) { group = []; return }
    const isBase = first.index === firstFloor?.index
    const isEnd = last.index === lastFloor?.index
    const name = tag(first.kind.mount)
    const vf = V - first.d - ft
    const res = resolve(spec, first.cab, pack)
    const st = pack.start ?? standardStart
    if (first.kind.worktop === true && spec.worktop && h.worktop > 0) {
      const near = isBase && !joined && !isCorner(first) ? pack.overhang : 0
      const far = isEnd && !isCorner(last) ? pack.overhang : 0
      const fr = isCorner(first) ? 0 : pack.overhang
      const edgeWidth = res.edge && !isCorner(first) ? st.edgeWidth : 0
      out.parts.push(box(`r${run}w${worktops}`, pack.words['worktop'] ?? '', res.worktop, pack.roles['worktop'] ?? '', name,
        first.u0 - near, last.u1 + far, vf - fr + edgeWidth, V, h.plinth + h.cabinet, h.plinth + h.cabinet + h.worktop))
      if (edgeWidth > 0) {
        out.parts.push(box(`r${run}w${worktops}e`, pack.words['edge'] ?? '', res.front, pack.roles['worktop'] ?? '', name,
          first.u0 - near, last.u1 + far, vf - fr, vf - fr + edgeWidth, h.plinth + h.cabinet, h.plinth + h.cabinet + h.worktop))
      }
      worktops++
    }
    if (spec.plinth && first.kind.mount === 'floor' && h.plinth > 0) {
      if (res.plinth === 'legs') {
        const legSize = st.leg
        const xs = [first.u0 + st.legInset, ...group.slice(0, -1).map((s) => s.u1 - legSize / 2), last.u1 - st.legInset - legSize]
        const rows = [vf + pack.plinthSetback, V - st.legInset - legSize]
        xs.forEach((u, k) => rows.forEach((v, j) => {
          out.parts.push(box(`r${run}p${plinths}l${k}_${j}`, pack.words['leg'] ?? '', res.plinthMaterial, pack.roles['plinth'] ?? '', name,
            u, u + legSize, v, v + legSize, 0, h.plinth))
        }))
      } else {
        out.parts.push(box(`r${run}p${plinths}`, pack.words['plinth'] ?? '', res.plinthMaterial, pack.roles['plinth'] ?? '', name,
          first.u0, last.u1, vf + pack.plinthSetback, V, 0, h.plinth))
      }
      plinths++
    }
    group = []
  }
  for (const slot of slots.filter((s) => s.kind.mount === 'floor')) {
    const last = group[group.length - 1]
    if (last) {
      const a = resolve(spec, last.cab, pack), b = resolve(spec, slot.cab, pack)
      if (last.d !== slot.d || (last.kind.worktop === true) !== (slot.kind.worktop === true)
        || a.plinth !== b.plinth || a.plinthMaterial !== b.plinthMaterial || a.worktop !== b.worktop || a.edge !== b.edge
        || (a.front !== b.front && a.edge)) close()
    }
    group.push(slot)
  }
  close()
}

function front(leaf: Leaf, slot: Slot, id: string, material: string, group: string, vf: number, pack: KitchenSetup,
  res: Resolved, box: BoxFn, out: Kitchen) {
  const { edge, gap, thickness: ft } = pack.front
  const kind = leaf.front.type
  const own = leaf.front.appliance ? pack.appliance[leaf.front.appliance] : undefined
  const role = pack.roles['front'] ?? ''
  const st = pack.start ?? standardStart
  const glassy = kind === 'glass' || (kind === 'door' && res.style === 'glass')
  const paint = kind === 'appliance' ? (own?.material ?? material) : glassy ? (pack.materials['glass'] ?? material) : material
  const dressed = kind !== 'appliance'
  const cut = dressed && res.grip === 'channel' && st.channel < leaf.height / 2 ? st.channel : 0
  const low = slot.kind.mount === 'wall'
  const reach = dressed && res.style === 'frame' ? st.railReach : 0
  const word = kind === 'drawers' ? 'drawer' : kind === 'glass' ? 'glass' : 'door'
  const motion = own?.motion ?? (kind === 'drawers' ? 'slide' : 'door')
  const lo = leaf.top - leaf.height
  const mid = leaf.index
  const leafBox = (suffix: string, u0: number, u1: number, name: string) =>
    box(id + `f${mid}` + suffix, name, paint, role, group, u0, u1, vf, vf + ft, lo + (low ? cut : 0), leaf.top - (low ? 0 : cut))
  const dress = (suffix: string, a: number, b: number, hinge: HingeSide | undefined) => {
    if (!dressed) return
    const key = id + `f${mid}` + suffix
    const top = leaf.top - (low ? 0 : cut), bottom = lo + (low ? cut : 0)
    if (res.style === 'frame') {
      const r = Math.min(st.rail, (b - a) / 3, (top - bottom) / 3)
      const rails: [number, number, number, number][] = [[a, a + r, bottom, top], [b - r, b, bottom, top], [a + r, b - r, top - r, top], [a + r, b - r, bottom, bottom + r]]
      rails.forEach((rail, k) => out.parts.push(box(key + `r${k}`, pack.words['frame'] ?? '', paint, role, group, rail[0], rail[1], vf - reach, vf, rail[2], rail[3])))
    }
    if (res.grip === 'handle') {
      const nearV = vf - reach - st.handleReach, farV = vf - reach
      if (kind === 'drawers') {
        const length = Math.min(st.handleLength, (b - a) * 0.6), m = (a + b) / 2
        const z1 = Math.max(bottom + st.handleWidth, top - st.handleInset)
        out.parts.push(box(key + 'g', pack.words['handle'] ?? '', material, role, group, m - length / 2, m + length / 2, nearV, farV, z1 - st.handleWidth, z1))
      } else {
        const length = Math.min(st.handleLength, (top - bottom) * 0.6)
        const u = hinge === 'left' ? b - st.handleInset - st.handleWidth : a + st.handleInset
        const z0 = low ? bottom + st.handleInset : Math.max(bottom, top - st.handleInset - length)
        out.parts.push(box(key + 'g', pack.words['handle'] ?? '', material, role, group, u, u + st.handleWidth, nearV, farV, z0, z0 + length))
      }
    }
  }
  const name = own?.name ?? pack.words[word] ?? ''
  const u0 = slot.u0 + edge, u1 = slot.u1 - edge
  if (kind === 'drawers') {
    out.parts.push(leafBox('', u0, u1, name))
    dress('', u0, u1, undefined)
    if (!(slot.d - pack.drawer.reserve > 0)) throw new DrawsError(`${id}: drawer does not fit`)
    return
  }
  if (motion === 'flap') {
    out.parts.push(leafBox('', u0, u1, own?.name ?? pack.words['flap'] ?? name))
    dress('', u0, u1, undefined)
    return
  }
  if (leaf.side === 'pair') {
    const leafW = (u1 - u0 - gap) / 2
    const halves: [string, number, number, HingeSide][] = [['a', u0, u0 + leafW, 'left'], ['b', u1 - leafW, u1, 'right']]
    for (const [suffix, a, b, hinge] of halves) {
      out.parts.push(leafBox(suffix, a, b, name))
      dress(suffix, a, b, hinge)
    }
  } else {
    out.parts.push(leafBox('', u0, u1, name))
    dress('', u0, u1, leaf.side)
  }
}
