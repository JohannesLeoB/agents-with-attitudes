// Port of Logic/Kitchen.swift (parts only; door and drawer motion units are left out of the prototype).
import {
  DrawsError, resolve, standardStart, type Cabinet, type CabinetMount, type Front, type FrontType, type HingeSide, type KindSetup,
  type KitchenRun, type KitchenSetup, type KitchenSpec, type Part, type Resolved, type VariantHeights,
} from './model'

/** A size that cannot be built; `code` names why, the caller words it for the user. */
export class SizeError extends DrawsError {
  constructor(readonly code: 'tooSmall') { super(code) }
}

/** What is wrong with one cabinet. The cabinet stays drawn as far as it can be; the caller words the problem for the user and marks the cabinet. */
export type ProblemCode =
  | 'unknownKind' | 'size' | 'noHost' | 'overlap'
  | 'noDrawers' | 'unknownDrawer' | 'frontSize' | 'tooTall' | 'noHeightLeft' | 'tooLow'
  | 'doesNotFit' | 'drawerDoesNotFit' | 'noCorner'
export interface Problem { id: string; run: number; index: number; code: ProblemCode; args: string[] }

export interface Kitchen { parts: Part[]; materials: string[]; problems: Problem[] }

interface Frame { ox: number; oy: number; turn: number }
const cosOf = (f: Frame) => [1, 0, -1, 0][f.turn / 90]
const sinOf = (f: Frame) => [0, 1, 0, -1][f.turn / 90]
const point = (f: Frame, u: number, v: number) => ({ x: f.ox + u * cosOf(f) - v * sinOf(f), y: f.oy + u * sinOf(f) + v * cosOf(f) })

interface Slot { index: number; cab: Cabinet; kind: KindSetup; u0: number; u1: number; h: number; d: number; z0: number }
const slotWidth = (s: Slot) => s.u1 - s.u0
const isCorner = (s: Slot) => s.kind.cornerDepths !== undefined

interface Leaf { front: Front; side: HingeSide; height: number; top: number; index: number }

/** The front a kind names: one of the generator's front types, or an appliance of the pack. */
export function make(f: string, pack: KitchenSetup): Front | undefined {
  if (['door', 'drawers', 'appliance', 'open', 'glass'].includes(f)) return { type: f as Front['type'] }
  if (pack.appliance[f]) return { type: 'appliance', appliance: f }
  return undefined
}

/** A size above zero, or undefined when the value cannot be drawn. */
function size(value: number | undefined, fallback: number): number | undefined {
  const v = value ?? fallback
  return Number.isFinite(v) && v > 0 ? v : undefined
}

// Swift's String(format: "%g") for the corner depth table key.
const g = (w: number) => String(Number(w.toPrecision(6)))

/** The one chain for a cabinet's size: its own value, else the variant's carcass height for cabinets under a worktop, else the pack's kind. */
export function cabinetSize(cab: Cabinet, kind: KindSetup, width: number, carcass?: number): { h: number; d: number } {
  const table = kind.cornerDepths?.[g(width)]
  return { h: cab.height ?? (kind.worktop === true && carcass !== undefined ? carcass : kind.height), d: cab.depth ?? table ?? kind.depth }
}

/** The most shelves that physically fit: n shelves of the plate thickness between the top and bottom panel, n·panel ≤ height − 2·panel. Without a plate thickness nothing stops them. */
export function shelfLimit(height: number, pack: KitchenSetup): number {
  const p = pack.panel
  if (!(p > 0)) return Infinity
  return Math.max(0, Math.floor(height / p) - 2)
}

const frontsOf = (cab: Cabinet, pack: KitchenSetup): Front[] => {
  const fallback = make(pack.kinds[cab.kind]?.front ?? '', pack)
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

function layout(run: KitchenRun, index: number, pack: KitchenSetup, carcass: number | undefined, problems: Problem[]): Slot[] {
  const slots: Slot[] = []
  let floor = 0
  const hang = pack.heights.plinth + pack.heights.cabinet + pack.heights.worktop + pack.wallGap
  run.items.forEach((cab, n) => {
    const id = `r${index}c${n}`
    const report = (code: ProblemCode, ...args: string[]) => problems.push({ id, run: index, index: n, code, args })
    let kind = pack.kinds[cab.kind]
    if (!kind) return report('unknownKind', cab.kind)
    let host: Slot | undefined
    if (kind.mount === 'stack') {
      const previous = slots[slots.length - 1]
      if (previous && previous.kind.carries === true) host = previous
      else {
        // A top cabinet without a host hangs like a wall cabinet and says so.
        report('noHost')
        kind = { ...kind, mount: 'wall' }
      }
    }
    const w = size(cab.width, host ? slotWidth(host) : kind.width)
    if (w === undefined) return report('size', 'width')
    const own = cabinetSize(cab, kind, w, carcass)
    const h = size(own.h, kind.height)
    if (h === undefined) return report('size', 'height')
    const d = size(own.d, kind.depth)
    if (d === undefined) return report('size', 'depth')
    const z0 = kind.mount === 'wall' ? hang : kind.mount === 'stack' ? (host?.z0 ?? 0) + (host?.h ?? 0) : pack.heights.plinth
    let u0: number
    if (host) {
      u0 = host.u0
    } else if (kind.mount === 'wall') {
      // A wall cabinet hangs where it was placed: over the cabinet it follows, or next to the wall cabinet it follows.
      const before = slots[slots.length - 1]
      u0 = !before ? 0 : before.kind.mount === 'wall' ? before.u1 : before.u0
      const crowded = slots.some((s) => s.u0 < u0 + w - 0.5 && s.u1 > u0 + 0.5 && (s.kind.mount === 'wall' || s.z0 + s.h > z0 + 0.5))
      if (crowded) report('overlap')
    } else {
      u0 = floor
      floor += w
    }
    slots.push({ index: n, cab, kind, u0, u1: u0 + w, h, d, z0 })
  })
  return slots
}

const defined = (own: object | undefined) => Object.fromEntries(Object.entries(own ?? {}).filter(([, v]) => v !== undefined))

/** The pack with the variant's own heights, plate thickness, back thickness and construction values put over it. */
function applyOwn(setup: KitchenSetup, spec: KitchenSpec): KitchenSetup {
  const withHeights: KitchenSetup = spec.heights ? { ...setup, heights: { ...setup.heights, ...defined(spec.heights) } } : setup
  if (!spec.construction) return withHeights
  const { panel, back, ...rest } = defined(spec.construction) as NonNullable<KitchenSpec['construction']>
  return { ...withHeights, ...(panel !== undefined ? { panel } : {}), ...(back !== undefined ? { back } : {}), construction: { ...withHeights.construction, ...rest } }
}

/** The variant's own values as the generator takes them. */
export const ownHeights = (h?: VariantHeights): KitchenSpec['heights'] =>
  h && (h.plinth !== undefined || h.carcass !== undefined || h.worktop !== undefined) ? { plinth: h.plinth, cabinet: h.carcass, worktop: h.worktop } : undefined
export const ownConstruction = (h?: VariantHeights): KitchenSpec['construction'] => {
  if (!h) return undefined
  const { panel, back, grooveOffset, backAllowance, shelfPlay, shelfSetback } = h
  return [panel, back, grooveOffset, backAllowance, shelfPlay, shelfSetback].some((v) => v !== undefined) ? { panel, back, grooveOffset, backAllowance, shelfPlay, shelfSetback } : undefined
}

/** `construct`: the carcass of every cabinet as real parts (sides, bottom, top, back, shelves), without fronts, worktop or appliances. */
export interface GenerateOptions { construct?: boolean }

export function generate(spec: KitchenSpec, setup: KitchenSetup, options: GenerateOptions = {}): Kitchen {
  const pack = applyOwn(setup, spec)
  const runs = spec.runs
  if (!runs.length || runs.some((r) => !r.items.length)) throw new DrawsError('empty')
  const prefix = spec.prefix ?? ''
  const ft = pack.front.thickness
  const base = pack.kinds[pack.defaultKind]
  if (!base) throw new DrawsError('pack: default kind')
  const wallLine = ft + base.depth
  const out: Kitchen = { parts: [], materials: [], problems: [] }
  const frames: Frame[] = [], layouts: Slot[][] = []
  runs.forEach((run, i) => {
    let turn = run.turn ?? 0
    let origin = run.origin
    if (!origin) {
      const last = layouts[i - 1]?.[layouts[i - 1].length - 1]
      if (i > 0 && last && isCorner(last)) {
        origin = point(frames[i - 1], last.u1 - wallLine, wallLine - last.d - ft)
        turn = (frames[i - 1].turn + 270) % 360
      } else {
        // Nothing to join to: the run stands where the first one starts, and says so.
        out.problems.push({ id: `r${i}c0`, run: i, index: 0, code: 'noCorner', args: [] })
        origin = { x: 0, y: 0 }
        turn = 0
      }
    }
    if (![0, 90, 180, 270].includes(turn)) throw new DrawsError(`turn ${turn}`)
    frames.push({ ox: origin.x, oy: origin.y, turn })
    layouts.push(layout(run, i, pack, spec.heights?.cabinet, out.problems))
  })
  const used = new Set<string>()
  layouts.forEach((slots, i) => emit(slots, i, runs[i].origin === undefined, frames[i], spec, pack, prefix, wallLine, out, used, options.construct === true))
  out.materials = [...used].sort()
  return out
}

type Report = (code: ProblemCode, ...args: string[]) => void

/**
 * The front leaves of a cabinet from top to bottom. A leaf that cannot be sized is left out and reported, a stack that is too tall for the carcass
 * falls back to the pack's shares; the cabinet stays drawn. `typed` are visible heights the user typed per leaf.
 */
function leaves(slot: Slot, stack: Front[], pack: KitchenSetup, typed: (number | undefined)[] | undefined, report: Report, plain = false): Leaf[] {
  const { edge, gap } = pack.front
  const blocks = stack.map((f) => {
    let weights = [1]
    if (f.type === 'drawers') {
      const names = f.drawers ?? pack.drawer.counts[String(f.count ?? 1)] ?? []
      if (!names.length) report('noDrawers')
      else weights = names.map((name) => {
        const share = pack.drawer.split[name]
        if (share > 0) return share
        report('unknownDrawer', name)
        return 1
      })
    }
    let span = plain ? undefined : f.height
    if (span === undefined && !plain && f.type === 'appliance' && f.appliance) {
      const own = pack.appliance[f.appliance]
      if (own && own.height > 0) span = own.height
    }
    if (span !== undefined && !(Number.isFinite(span) && span > 0)) {
      report('frontSize')
      span = undefined
    }
    return { front: f, weights, span, nominal: [] as (number | undefined)[] }
  })
  const count = blocks.reduce((sum, b) => sum + b.weights.length, 0)
  // A typed visible height is the leaf's slice less what the edge or the gap takes at its top and bottom.
  let at = 0
  for (const block of blocks) {
    block.nominal = block.weights.map((_, k) => {
      const index = at + k, height = plain ? undefined : typed?.[index]
      return height !== undefined && Number.isFinite(height) && height > 0 ? height + (index === 0 ? edge : gap / 2) + (index === count - 1 ? edge : gap / 2) : undefined
    })
    at += block.weights.length
    const set = block.nominal.filter((n): n is number => n !== undefined)
    if (block.span === undefined && set.length === block.weights.length) block.span = set.reduce((a, n) => a + n, 0)
  }
  const fixed = blocks.reduce((sum, b) => sum + (b.span ?? 0), 0)
  const flex = blocks.filter((b) => b.span === undefined).length
  const share = flex === 0 ? 0 : (slot.h - fixed) / flex
  if (!plain && (fixed > slot.h + 0.5 || (flex !== 0 && !(share > 0)))) {
    report(fixed > slot.h + 0.5 ? 'tooTall' : 'noHeightLeft')
    return leaves(slot, stack, pack, undefined, () => {}, true)
  }
  let cursor = slot.z0 + slot.h
  let index = 0
  const out: Leaf[] = []
  for (const block of blocks) {
    const span = block.span ?? share
    const set = block.nominal.filter((n): n is number => n !== undefined)
    const typedSum = set.reduce((a, n) => a + n, 0)
    const open = block.weights.filter((_, k) => block.nominal[k] === undefined).reduce((a, w) => a + w, 0)
    const rest = span - typedSum
    // Typed leaves keep their height; the others share what is left of the block by their weights.
    const useTyped = set.length === 0 || open === 0 || rest > 0
    if (!useTyped) report('tooTall')
    const total = block.weights.reduce((a, b) => a + b, 0)
    block.weights.forEach((weight, k) => {
      const own = useTyped ? block.nominal[k] : undefined
      const nominal = own ?? (useTyped && set.length ? (rest * weight) / open : (span * weight) / total)
      const top = cursor - (index === 0 ? edge : gap / 2)
      const bottom = cursor - nominal + (index === count - 1 ? edge : gap / 2)
      const height = top - bottom
      if (height > 0) {
        const side = block.front.side ?? (slotWidth(slot) >= pack.door.pairFrom ? 'pair' : pack.door.side)
        out.push({ front: block.front, side, height, top, index })
      } else {
        report('tooLow', String(index + 1))
      }
      cursor -= nominal
      index++
    })
  }
  return out
}

/** The fronts of one cabinet as the generator draws them: type and visible height, top to bottom, for the lists that let a front's height be typed. */
export function frontLeaves(cab: Cabinet, setup: KitchenSetup, own?: VariantHeights): { index: number; type: FrontType; height: number }[] {
  const spec: KitchenSpec = { runs: [{ origin: { x: 0, y: 0 }, turn: 0, items: [cab] }], worktop: false, plinth: true, wall: true, heights: ownHeights(own), construction: ownConstruction(own) }
  const pack = applyOwn(setup, spec)
  const slot = layout(spec.runs[0], 0, pack, spec.heights?.cabinet, [])[0]
  if (!slot) return []
  const stack = splitInlays(frontsOf(cab, pack), pack).rest
  return leaves(slot, stack, pack, cab.frontHeights, () => {}).filter((l) => l.front.type !== 'open').map((l) => ({ index: l.index, type: l.front.type, height: l.height }))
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
    const fallback = make(slot.kind.front, pack)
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
        // The free height between the panels is shared evenly in the gaps, so shelves never overlap each other or a panel.
        const gap = (slot.h - 2 * p - shelves * p) / (shelves + 1)
        const z = slot.z0 + p + gap * (k + 1) + p * k
        out.parts.push({ ...box(id + `s${k}`, w('shelf'), res.cabinet, role, group, slot.u0 + p + play, slot.u1 - p - play, vb + setback, rear, z, z + p), kind: 'shelf' })
      }
    } else {
      out.parts.push(box(id, title, res.cabinet, pack.roles['carcass'] ?? '', group, slot.u0, slot.u1, vb, V, slot.z0, z1))
    }
    const report: Report = (code, ...args) => out.problems.push({ id, run, index: slot.index, code, args })
    for (const leaf of leaves(slot, construct && !opening ? [] : stack, pack, cab.frontHeights, report)) {
      if (leaf.front.type === 'open') continue
      front(leaf, slot, id, leaf.front.material ?? res.front, group, vf, pack, res, box, out, report)
    }
    inlays.forEach((inlay, k) => {
      const own = inlay.appliance ? pack.appliance[inlay.appliance] : undefined
      const spot = own?.inlay
      if (!own || !spot) return
      if (spot.w > slotWidth(slot) || vf + spot.fromFront + spot.d > V) report('doesNotFit', own.name)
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
  res: Resolved, box: BoxFn, out: Kitchen, report: Report) {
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
    if (!(slot.d - pack.drawer.reserve > 0)) report('drawerDoesNotFit')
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
