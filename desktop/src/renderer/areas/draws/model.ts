// Port of Sources/Draws: Segment, Zone, Variant, Cabinet, Front, Part, KitchenSetup, KitchenSpec.

export type SegmentKind = 'plain' | 'door' | 'sink' | 'dishwasher' | 'drawers'
export interface Segment { width: number; kind: SegmentKind; count: number; code: string }

export type CabinetKind = 'base' | 'wall' | 'tall' | 'top' | 'cornerBase' | 'cornerWall' | 'open' | 'housing'
export const cabinetKinds: CabinetKind[] = ['base', 'wall', 'tall', 'top', 'cornerBase', 'cornerWall', 'open', 'housing']
export type CabinetMount = 'floor' | 'tall' | 'wall' | 'stack'
export type FrontType = 'door' | 'drawers' | 'appliance' | 'open' | 'glass'
export type HingeSide = 'left' | 'right' | 'pair'
export type Appliance = 'oven' | 'dishwasher' | 'fridge' | 'hob' | 'sink'
export const appliances: Appliance[] = ['oven', 'dishwasher', 'fridge', 'hob', 'sink']
export type GripStyle = 'handle' | 'channel' | 'push'
export type FrontStyle = 'flat' | 'frame' | 'glass'
export type PlinthStyle = 'panel' | 'legs'

export interface Front {
  type: FrontType
  side?: HingeSide
  drawers?: string[]
  count?: number
  appliance?: Appliance
  height?: number
  material?: string
}

export interface Features { grip?: GripStyle; style?: FrontStyle; plinth?: PlinthStyle; edge?: boolean }
export interface Materials { front?: string; cabinet?: string; worktop?: string; plinth?: string }

export interface Cabinet {
  kind: CabinetKind
  width?: number
  height?: number
  depth?: number
  /** Number of shelves; empty means the pack's spacing decides. */
  shelves?: number
  fronts?: Front[]
  name?: string
  features?: Features
  materials?: Materials
}

export interface Part {
  id: string
  name: string
  material: string
  x: number; y: number; z: number
  w: number; d: number; h: number
  role?: string
  group?: string
  /** What a construction part is, where a list needs it: `shelf`. */
  kind?: string
}

export type Split =
  | { t: 'door' } | { t: 'pair' } | { t: 'drawers'; n: number } | { t: 'drawerDoor' }
  | { t: 'appliance'; a: Appliance } | { t: 'open' } | { t: 'glass' }

export function splitFromName(name: string): Split | undefined {
  const key = name.toLowerCase()
  const fixed: Record<string, Split> = {
    door: { t: 'door' }, pair: { t: 'pair' }, drawerdoor: { t: 'drawerDoor' }, open: { t: 'open' }, glass: { t: 'glass' },
  }
  if (fixed[key]) return fixed[key]
  if (key.startsWith('drawers')) {
    const n = Number(key.slice(7))
    if (Number.isInteger(n) && key.length > 7) return { t: 'drawers', n }
  }
  if ((appliances as string[]).includes(key)) return { t: 'appliance', a: key as Appliance }
  return undefined
}

export interface CabinetOverride {
  kind?: CabinetKind
  height?: number
  depth?: number
  shelves?: number
  origin?: Record<string, string>
  split?: Split
  hinge?: HingeSide
}

export type CompartmentKind = 'drawer' | 'open' | 'shelves' | 'appliance'
export interface Compartment { kind: CompartmentKind; count: number }

export interface Zone {
  id: string
  name: string
  segments: string
  compartments: Compartment[][]
  overrides: CabinetOverride[]
}

export interface SketchPoint { x: number; y: number }
export interface SketchStroke { id: string; kind: 'line' | 'measure'; layer: string; from: SketchPoint; to: SketchPoint; certainty: string }
export interface SketchMark { id: string; symbol: string; layer: string; at: SketchPoint }
export interface SketchInk { id?: string; layer?: string; points: SketchPoint[]; widths?: number[] }
export interface Sketch {
  underlay?: { path: string; scale?: number; calibrated: boolean }
  strokes: SketchStroke[]
  marks: SketchMark[]
  inks: SketchInk[]
}

/** Kitchen heights a variant carries itself; every cabinet takes them over. Empty means the pack's value. */
export interface VariantHeights { plinth?: number; carcass?: number; worktop?: number }

export interface Variant {
  id: string
  heights: VariantHeights
  letter: string
  stage: string
  zones: Zone[]
  materials: Record<string, string>
  plinthLikeFront: boolean
  sketch: Sketch
}

export interface KitchenSetup {
  heights: { plinth: number; cabinet: number; worktop: number }
  front: { thickness: number; edge: number; gap: number }
  panel: number
  back: number
  shelf: number
  overhang: number
  wallGap: number
  plinthSetback: number
  door: { pairFrom: number; angle: number; flap: number; side: HingeSide }
  drawer: { split: Record<string, number>; counts: Record<string, string[]>; min: number; reserve: number }
  kinds: Record<string, KindSetup>
  appliance: Record<string, ApplianceSetup>
  materials: Record<string, string>
  words: Record<string, string>
  roles: Record<string, string>
  groups: Record<string, string>
  tints: Record<string, string>
  start?: StartSetup
  /** Construction values of a carcass; each one stays empty until the pack knows it. */
  construction?: Construction
}

/** Back groove offset (rear edge of the sides to the back's rear face), back allowance (how far the back reaches into the groove), shelf play (each side) and shelf setback (from the front edge), all in mm. */
export interface Construction { grooveOffset?: number; backAllowance?: number; shelfPlay?: number; shelfSetback?: number }

export interface KindSetup {
  mount: CabinetMount
  worktop?: boolean
  carries?: boolean
  width: number; height: number; depth: number
  name: string
  front: string
  cornerDepths?: Record<string, number>
}

export interface StartSetup {
  grip: GripStyle; style: FrontStyle; plinth: PlinthStyle; edge: boolean
  handleLength: number; handleWidth: number; handleReach: number; handleInset: number
  channel: number; rail: number; railReach: number; leg: number; legInset: number; edgeWidth: number
}

export const standardStart: StartSetup = {
  grip: 'push', style: 'flat', plinth: 'panel', edge: false, handleLength: 128, handleWidth: 12, handleReach: 20,
  handleInset: 40, channel: 20, rail: 50, railReach: 4, leg: 40, legInset: 30, edgeWidth: 4,
}

export interface ApplianceSetup {
  name: string; material: string; height: number; motion: string
  inlay?: { w: number; d: number; h: number; fromFront: number }
}

export interface KitchenRun { origin?: { x: number; y: number }; turn?: number; items: Cabinet[] }
export interface KitchenSpec {
  runs: KitchenRun[]
  /** The variant's own heights over the pack's: plinth, carcass (`cabinet`) and worktop. */
  heights?: Partial<KitchenSetup['heights']>
  worktop: boolean
  plinth: boolean
  wall: boolean
  prefix?: string
  features?: Features
  materials?: Materials
}

export interface LibraryCabinet {
  id: string
  name: string
  code: string
  mount: CabinetMount
  width?: number
  height?: number
  depth?: number
  fronts: { kind: FrontType; share: number }[]
  appliance: string
  kind: CabinetKind
  group: CabinetGroup
}

export type CabinetGroup = 'base' | 'tall' | 'wall' | 'appliance' | 'finish'
export const cabinetGroups: CabinetGroup[] = ['base', 'tall', 'wall', 'appliance', 'finish']
export const groupOf = (mount: CabinetMount): CabinetGroup => (mount === 'floor' ? 'base' : mount === 'tall' ? 'tall' : 'wall')

export interface Resolved {
  grip: GripStyle; style: FrontStyle; plinth: PlinthStyle; edge: boolean
  front: string; cabinet: string; worktop: string; plinthMaterial: string
}

export function resolve(spec: KitchenSpec, cab: Cabinet, pack: KitchenSetup): Resolved {
  const start = pack.start ?? standardStart
  return {
    grip: cab.features?.grip ?? spec.features?.grip ?? start.grip,
    style: cab.features?.style ?? spec.features?.style ?? start.style,
    plinth: cab.features?.plinth ?? spec.features?.plinth ?? start.plinth,
    edge: cab.features?.edge ?? spec.features?.edge ?? start.edge,
    front: cab.materials?.front ?? spec.materials?.front ?? pack.materials['front'] ?? '',
    cabinet: cab.materials?.cabinet ?? spec.materials?.cabinet ?? pack.materials['carcass'] ?? '',
    worktop: cab.materials?.worktop ?? spec.materials?.worktop ?? pack.materials['worktop'] ?? '',
    plinthMaterial: cab.materials?.plinth ?? spec.materials?.plinth ?? pack.materials['plinth'] ?? '',
  }
}

export class DrawsError extends Error {}

// Variant decoding with the same fallbacks as Variant/Zone/CabinetOverride init(from:).
/** What a stored variant may hold: every field optional, as older files lack some. */
interface RawZone { id?: string; name?: string; segments?: string; compartments?: Compartment[][]; overrides?: (Partial<Omit<CabinetOverride, 'split'>> & { split?: unknown })[] }
interface RawVariant {
  id?: string; letter?: string; stage?: string; heights?: VariantHeights; zones?: RawZone[]; segments?: string; materials?: Record<string, string>
  plinthLikeFront?: boolean; sketch?: Partial<Sketch> & { strokes?: Partial<SketchStroke>[] }
}

export function decodeVariant(raw: RawVariant | null | undefined): Variant {
  const zonesRaw: RawZone[] = Array.isArray(raw?.zones) ? raw.zones : []
  const zones = zonesRaw.map(decodeZone)
  const sketch = raw?.sketch ?? {}
  return {
    id: String(raw?.id ?? crypto.randomUUID()),
    letter: String(raw?.letter ?? ''),
    heights: Object.fromEntries((['plinth', 'carcass', 'worktop'] as const).flatMap((k) => (typeof raw?.heights?.[k] === 'number' && raw.heights[k]! >= (k === 'carcass' ? 1 : 0) ? [[k, raw.heights[k]]] : []))),
    stage: String(raw?.stage ?? 'planning'),
    zones: zones.length ? zones : [decodeZone({ segments: raw?.segments ?? '' })],
    materials: raw?.materials ?? {},
    plinthLikeFront: raw?.plinthLikeFront ?? true,
    sketch: {
      underlay: sketch.underlay,
      strokes: (sketch.strokes ?? []).map((s) => ({ ...s, layer: s.layer ?? '', certainty: s.certainty ?? 'estimated' }) as SketchStroke),
      marks: sketch.marks ?? [],
      inks: sketch.inks ?? [],
    },
  }
}

function decodeZone(raw: RawZone | null | undefined): Zone {
  return {
    id: String(raw?.id ?? crypto.randomUUID()),
    name: raw?.name ?? '',
    segments: raw?.segments ?? '',
    compartments: raw?.compartments ?? [],
    overrides: (raw?.overrides ?? []).map((o) => ({
      kind: o?.kind, height: o?.height, depth: o?.depth, shelves: typeof o?.shelves === 'number' && Number.isInteger(o.shelves) && o.shelves >= 0 ? o.shelves : undefined, hinge: o?.hinge, origin: o?.origin,
      split: typeof o?.split === 'string' ? splitFromName(o.split) : undefined,
    })),
  }
}
