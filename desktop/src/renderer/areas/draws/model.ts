// Port of Sources/Draws: Segment, Zone, Variant, Cabinet, Front, Part, KitchenSetup, KitchenSpec.

/** One cabinet of the zone text: its width, the shorthand letters after it and the count a counted shorthand (drawers) carries. */
export interface Segment { width: number; count: number; code: string }

/** What a cabinet is: a key of the pack's kinds. */
export type CabinetKind = string
export type CabinetMount = 'floor' | 'tall' | 'wall' | 'stack'
export type FrontType = 'door' | 'drawers' | 'appliance' | 'open' | 'glass'
export type HingeSide = 'left' | 'right' | 'pair'
/** A key of the pack's appliances. */
export type Appliance = string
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

/** What a counted shorthand such as `3s` means: a count for the segment before it. Every other number is a width, whatever its size. */
export const isDrawerCount = (number: number, letters: string, counted: string[]): boolean => counted.includes(letters) && number > 0 && number < 10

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
  /** Typed visible height of each front in the order they are drawn, top to bottom; empty means the pack's shares. */
  frontHeights?: (number | undefined)[]
  /** What the cabinet's catalogue type says it is, for the pack's hints. */
  tags?: string[]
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
  // Any other name is an appliance of the pack; the plan ignores a name the pack does not know.
  return key ? { t: 'appliance', a: key } : undefined
}

export interface CabinetOverride {
  kind?: CabinetKind
  height?: number
  depth?: number
  shelves?: number
  origin?: Record<string, string>
  split?: Split
  hinge?: HingeSide
  /** Typed visible height of each front, top to bottom; `null` leaves that front to the pack's shares. */
  frontHeights?: (number | null)[]
  /** The look of this cabinet's fronts where it differs from the kitchen's. */
  features?: Features
  materials?: Materials
}

export type CompartmentKind = 'drawer' | 'open' | 'shelves' | 'appliance' | 'panel'
/** One Fach of a cabinet: drawers (count), an appliance of the pack, a door with shelves, an open shelf or a panel. `height` is the Fach's own height; empty shares what is left. */
export interface Compartment {
  kind: CompartmentKind; count: number; height?: number; appliance?: string
  /** The article of an appliance Fach, picked from a catalogue (a Stash dataset), and the niche it stands in, in mm. */
  article?: { dataset: string; id: string; name: string }
  niche?: { width?: number; height?: number }
  /** The drawer system of a drawer Fach: a system of Resources/draws_runners.json. */
  system?: string
}

export interface Zone {
  id: string
  name: string
  segments: string
  compartments: Compartment[][]
  overrides: CabinetOverride[]
  /** The zone continues the one before it round a corner: the two form one L-shaped kitchen. */
  join: boolean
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

/** The values a variant carries itself over the pack's: three kitchen heights and the construction values; every cabinet takes them over. Empty means the pack's value. */
export interface VariantHeights {
  plinth?: number; carcass?: number; worktop?: number
  panel?: number; back?: number
  grooveOffset?: number; backAllowance?: number; shelfPlay?: number; shelfSetback?: number
}
export const heightKeys = ['plinth', 'carcass', 'worktop'] as const
export const constructionKeys = ['panel', 'back', 'grooveOffset', 'backAllowance', 'shelfPlay', 'shelfSetback'] as const
export type OwnKey = (typeof heightKeys)[number] | (typeof constructionKeys)[number]

export interface Variant {
  id: string
  heights: VariantHeights
  letter: string
  stage: string
  zones: Zone[]
  materials: Record<string, string>
  /** The look the user chose for the whole kitchen: grip, front style, plinth, edge. Empty means the pack's start. */
  features: Features
  /** The room of the work, when its measures are known. */
  room: { width?: number; depth?: number; height?: number }
  /** What the title block of the plan says besides the project: the revision and who drew it. */
  plan: { revision: string; drafter: string }
  plinthLikeFront: boolean
  sketch: Sketch
}

/** A shorthand after a width in the zone text: the fronts it stands for; a counted one (drawers) takes its count from the text. */
export interface Shorthand { fronts: Front[]; counted?: boolean }

export interface KitchenSetup {
  /** The kind a plain width stands for, and the one that sets the wall line. */
  defaultKind: string
  shorthand: Record<string, Shorthand>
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
  /** The variant's own plate thickness, back thickness and construction values over the pack's. */
  construction?: Partial<Pick<KitchenSetup, 'panel' | 'back'> & Construction>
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
  tags?: string[]
  /** Fächer the type brings with it (a type the user defined in the Konfigurator). */
  fits?: Compartment[]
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
interface RawZone { id?: string; name?: string; join?: boolean; segments?: string; compartments?: Compartment[][]; overrides?: (Partial<Omit<CabinetOverride, 'split'>> & { split?: unknown })[] }
interface RawVariant {
  id?: string; letter?: string; stage?: string; heights?: VariantHeights; construction?: VariantHeights; zones?: RawZone[]; segments?: string; materials?: Record<string, string>
  features?: Features; room?: { width?: unknown; depth?: unknown; height?: unknown }; plan?: { revision?: unknown; drafter?: unknown }; plinthLikeFront?: boolean; sketch?: Partial<Sketch> & { strokes?: Partial<SketchStroke>[] }
}

export function decodeVariant(raw: RawVariant | null | undefined): Variant {
  const zonesRaw: RawZone[] = Array.isArray(raw?.zones) ? raw.zones : []
  const zones = zonesRaw.map(decodeZone)
  const sketch = raw?.sketch ?? {}
  return {
    id: String(raw?.id ?? crypto.randomUUID()),
    letter: String(raw?.letter ?? ''),
    heights: ownValues(raw),
    stage: String(raw?.stage ?? 'planning'),
    zones: zones.length ? zones : [decodeZone({ segments: raw?.segments ?? '' })],
    materials: raw?.materials ?? {},
    features: decodeFeatures(raw?.features),
    room: decodeRoom(raw?.room),
    plan: { revision: String(raw?.plan?.revision ?? ''), drafter: String(raw?.plan?.drafter ?? '') },
    plinthLikeFront: raw?.plinthLikeFront ?? true,
    sketch: {
      underlay: sketch.underlay,
      strokes: (sketch.strokes ?? []).map((s) => ({ ...s, layer: s.layer ?? '', certainty: s.certainty ?? 'estimated' }) as SketchStroke),
      marks: sketch.marks ?? [],
      inks: sketch.inks ?? [],
    },
  }
}

function decodeRoom(raw: { width?: unknown; depth?: unknown; height?: unknown } | undefined): Variant['room'] {
  const positive = (n: unknown) => (typeof n === 'number' && n > 0 ? n : undefined)
  return { width: positive(raw?.width), depth: positive(raw?.depth), height: positive(raw?.height) }
}

const grips: GripStyle[] = ['handle', 'channel', 'push'], styles: FrontStyle[] = ['flat', 'frame', 'glass'], plinths: PlinthStyle[] = ['panel', 'legs']
function decodeFeatures(raw: Features | undefined): Features {
  const found: Features = {}
  if (raw?.grip && grips.includes(raw.grip)) found.grip = raw.grip
  if (raw?.style && styles.includes(raw.style)) found.style = raw.style
  if (raw?.plinth && plinths.includes(raw.plinth)) found.plinth = raw.plinth
  if (typeof raw?.edge === 'boolean') found.edge = raw.edge
  return found
}

/** The typed kitchen heights and construction values of a stored variant: a number counts, anything else is the pack's. */
function ownValues(raw: RawVariant | null | undefined): VariantHeights {
  const found: Record<string, number> = {}
  for (const [source, keys] of [[raw?.heights, heightKeys], [raw?.construction, constructionKeys]] as const) {
    for (const k of keys) {
      const value = (source as Record<string, unknown> | undefined)?.[k]
      if (typeof value === 'number' && Number.isFinite(value) && (positiveKeys.has(k) ? value > 0 : value >= 0)) found[k] = value
    }
  }
  return found
}

/** Values that have to be above zero; the others may be 0 (no plinth, no worktop, no groove). */
export const positiveKeys = new Set<string>(['carcass', 'panel', 'back'])

function decodeZone(raw: RawZone | null | undefined): Zone {
  return {
    id: String(raw?.id ?? crypto.randomUUID()),
    name: raw?.name ?? '',
    segments: raw?.segments ?? '',
    compartments: raw?.compartments ?? [],
    join: raw?.join === true,
    overrides: (raw?.overrides ?? []).map((o) => ({
      kind: o?.kind, features: o?.features, materials: o?.materials, height: o?.height, depth: o?.depth, frontHeights: Array.isArray(o?.frontHeights) ? o.frontHeights : undefined, shelves: typeof o?.shelves === 'number' && Number.isInteger(o.shelves) && o.shelves >= 0 ? o.shelves : undefined, hinge: o?.hinge, origin: o?.origin,
      split: typeof o?.split === 'string' ? splitFromName(o.split) : undefined,
    })),
  }
}
