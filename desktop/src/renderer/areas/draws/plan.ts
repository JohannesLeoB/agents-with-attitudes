// Port of SegmentParser and PlanEngine (+Drawing, +Library): zone text -> KitchenSpec.
import {
  appliances, cabinetKinds, isDrawerCount, type Appliance, type Cabinet, type CabinetOverride, type Compartment, type Front, type FrontType, type KindSetup, type KitchenSetup, type KitchenSpec, type Part, type VariantHeights, type LibraryCabinet, type Segment, type SegmentKind, type Split, type Variant, type Zone, groupOf,
} from './model'
import type { CatalogueEntry } from './catalogue'
import { defaultShelves, generate, make, ownConstruction, ownHeights } from './kitchen'

const grouping = new Set(['.', ' ', ' ', "'"])
const separators = /[ \t\n\r,;]+/
const isDigit = (c: string) => c >= '0' && c <= '9'
const isLetter = (c: string) => /\p{L}/u.test(c)

function segmentKind(letters: string): SegmentKind {
  switch (letters) {
    case 't': return 'door'
    case 'sp': return 'sink'
    case 'gs': return 'dishwasher'
    case 's': return 'drawers'
    default: return 'plain'
  }
}

export function parseSegments(text: string): Segment[] {
  const segments: Segment[] = []
  for (const token of text.toLowerCase().split(separators).filter(Boolean)) {
    let end = 0
    while (end < token.length && (isDigit(token[end]) || grouping.has(token[end]))) end++
    const run = token.slice(0, end)
    const letters = [...token.slice(end)].filter(isLetter).join('')
    const digits = [...run].filter(isDigit).join('')
    if (!digits) continue
    const number = Number(digits)
    if (isDrawerCount(number, letters) && segments.length) {
      segments[segments.length - 1].kind = 'drawers'
      segments[segments.length - 1].count = number
    } else if (number > 0) {
      segments.push({ width: number, kind: segmentKind(letters), count: letters === 's' ? 1 : 0, code: letters })
    }
  }
  return segments
}

const code = (text: string) => [...text.toLowerCase()].filter(isLetter).join('')

/** A short code of letters for the nth catalogue type: ka, kb, … kz, kaa, … It is what the zone text carries after the width. */
const typeCode = (n: number): string => {
  let code = '', rest = n
  do { code = String.fromCharCode(97 + (rest % 26)) + code; rest = Math.floor(rest / 26) - 1 } while (rest >= 0)
  return 'k' + code
}

export function packLibrary(pack: KitchenSetup, types: CatalogueEntry[] = []): LibraryCabinet[] {
  const kinds = cabinetKinds.flatMap((kind): LibraryCabinet[] => {
    const own = pack.kinds[kind]
    if (!own) return []
    const mount = own.mount === 'floor' ? (own.carries === true ? 'tall' : 'floor') : 'wall'
    return [{ id: 'pack/' + kind, name: own.name, code: code(kind), mount, width: Math.round(own.width), fronts: [], appliance: '', kind,
      group: (appliances as string[]).includes(own.front) ? 'appliance' : groupOf(mount) }]
  })
  const base = pack.kinds['base']
  const width = base ? Math.round(base.width) : undefined
  const devices = appliances.flatMap((device): LibraryCabinet[] => {
    const own = pack.appliance[device]
    if (!own || Object.values(pack.kinds).some((k) => k.front === device)) return []
    return [{ id: 'pack/' + device, name: own.name, code: code(device), mount: 'floor', width, fronts: [], appliance: own.name, kind: 'base', group: 'appliance' }]
  })
  const typed = types.flatMap((type, n): LibraryCabinet[] => {
    const own = pack.kinds[type.kind]
    if (!own) return []
    const mount = own.mount === 'floor' ? (own.carries === true ? 'tall' : 'floor') : 'wall'
    return [{ id: 'catalogue/' + type.id, name: type.name, code: typeCode(n), mount, width: type.width, height: type.height, fronts: type.fronts, appliance: '', kind: type.kind, group: type.group }]
  })
  return [...kinds, ...devices, ...typed]
}

function splitFronts(split: Split, pack: KitchenSetup): Front[] | undefined {
  switch (split.t) {
    case 'door': return [{ type: 'door', side: pack.door.side }]
    case 'pair': return [{ type: 'door', side: 'pair' }]
    case 'drawers': return pack.drawer.counts[String(split.n)] ? [{ type: 'drawers', count: split.n }] : undefined
    case 'drawerDoor': return [{ type: 'drawers', count: 1, height: 2 * pack.drawer.min }, { type: 'door' }]
    case 'appliance': return [{ type: 'appliance', appliance: split.a }]
    case 'open': return [{ type: 'open' }]
    case 'glass': return [{ type: 'glass' }]
  }
}

/** The look a variant chooses for its kitchen: materials by part (front, carcass, worktop, plinth) and features. The plinth takes the front's material when the variant says so. */
export function lookOf(variant: Pick<Variant, 'materials' | 'features' | 'plinthLikeFront'>): Pick<KitchenSpec, 'materials' | 'features'> {
  const m = variant.materials
  const front = m['front'] || undefined
  return {
    features: variant.features,
    materials: { front, cabinet: m['carcass'] || undefined, worktop: m['worktop'] || undefined, plinth: (variant.plinthLikeFront ? front : undefined) ?? (m['plinth'] || undefined) },
  }
}

export function kitchenSpec(zone: Zone, library: LibraryCabinet[], pack: KitchenSetup, prefix = '', heights?: VariantHeights, look?: Pick<KitchenSpec, 'materials' | 'features'>): KitchenSpec | undefined {
  const segments = parseSegments(zone.segments)
  if (!segments.length) return undefined
  const items = segments.map((segment, index) =>
    cabinet(segment, zone.compartments[index] ?? [], zone.overrides[index] ?? {}, library, pack))
  return { runs: [{ origin: { x: 0, y: 0 }, turn: 0, items }], worktop: true, plinth: true, wall: true, prefix: prefix || undefined, heights: ownHeights(heights), construction: ownConstruction(heights), ...look }
}

/** The count of the cabinet's `shelves` compartment: what older files hold as the user's shelf count. */
const shelvesBase = (fits: Compartment[]): number | undefined => fits.find((f) => f.kind === 'shelves')?.count

/** The shelf count a cabinet has without its own override: the compartment's count, else the pack's default for the height. */
export const shelfFallback = (zone: Zone, index: number, cab: Cabinet, height: number, pack: KitchenSetup): number =>
  shelvesBase(zone.compartments[index] ?? []) ?? defaultShelves(cab, height, pack)

/** What a cabinet is, by its own name, its appliance or its kind. */
export function cabinetTitle(cab: Cabinet, pack: KitchenSetup): string {
  const device = cab.fronts?.find((f) => f.type === 'appliance' && f.appliance)?.appliance
  return cab.name ?? (device ? pack.appliance[device]?.name : undefined) ?? pack.kinds[cab.kind]?.name ?? ''
}

/** The construction parts of one cabinet alone: no fronts, worktop or neighbours; a cabinet that needs a host or hangs high stands on its own at the floor. */
export function cabinetParts(cab: Cabinet, setup: KitchenSetup, heights?: VariantHeights): Part[] {
  const kind = setup.kinds[cab.kind]
  if (!kind) return []
  const own: KindSetup = kind.mount === 'floor' ? kind : { ...kind, mount: 'wall' }
  const pack = own === kind ? setup : { ...setup, kinds: { ...setup.kinds, [cab.kind]: own } }
  const spec: KitchenSpec = { runs: [{ origin: { x: 0, y: 0 }, turn: 0, items: [cab] }], worktop: false, plinth: true, wall: true, prefix: 'k', heights: ownHeights(heights), construction: ownConstruction(heights) }
  const parts = generate(spec, pack, { construct: true }).parts
  if (kind.mount === 'floor' || !parts.length) return parts
  const low = Math.min(...parts.map((p) => p.z))
  return parts.map((p) => ({ ...p, z: p.z - low }))
}

/** PlanEngine.cabinet(zone, at:): the cabinet one segment of a zone stands for. */
export function cabinetFor(zone: Zone, index: number, library: LibraryCabinet[], pack: KitchenSetup): Cabinet {
  const segment = parseSegments(zone.segments)[index]
  return cabinet(segment, zone.compartments[index] ?? [], zone.overrides[index] ?? {}, library, pack)
}

function cabinet(segment: Segment, fits: Compartment[], override: CabinetOverride, library: LibraryCabinet[], pack: KitchenSetup): Cabinet {
  const made = stock(segment, fits, override.height, library, pack)
  if (override.kind && override.kind !== made.kind) {
    made.kind = override.kind
    made.fronts = undefined
    made.height = undefined
    made.depth = undefined
  }
  if (override.height !== undefined) made.height = override.height
  if (override.depth !== undefined) made.depth = override.depth
  const set = shelvesBase(fits)
  if (override.shelves !== undefined) made.shelves = override.shelves
  else if (set !== undefined) made.shelves = set
  if (override.split) {
    const fronts = splitFronts(override.split, pack)
    if (fronts) made.fronts = fronts
  }
  if (override.frontHeights?.some((h) => h !== null && h !== undefined)) made.frontHeights = override.frontHeights.map((h) => h ?? undefined)
  // The hinge the user chose wins, also over the pair a wide door would get.
  if (override.hinge) {
    const fallback = make(pack.kinds[made.kind]?.front ?? '')
    const stack = (made.fronts ?? (fallback ? [fallback] : [])).map((f) => ({ ...f }))
    for (const front of stack) if (front.type === 'door' || front.type === 'glass') front.side = override.hinge
    made.fronts = stack
  }
  return made
}

function applianceNamed(name: string, pack: KitchenSetup): Appliance | undefined {
  const wanted = name.trim().toLowerCase()
  if (!wanted) return undefined
  return appliances.find((d) => d === wanted || pack.appliance[d]?.name.toLowerCase() === wanted)
}

function bandFront(type: FrontType, height: number | undefined, device?: Appliance): Front {
  switch (type) {
    case 'door': case 'open': case 'glass': return { type, height }
    case 'drawers': return { type: 'drawers', count: 1, height }
    case 'appliance': return device ? { type: 'appliance', appliance: device, height } : { type: 'open', height }
  }
}

function stock(segment: Segment, fits: Compartment[], wanted: number | undefined, library: LibraryCabinet[], pack: KitchenSetup): Cabinet {
  const width = segment.width
  const own = segment.code ? library.find((c) => c.code === segment.code) : undefined
  if (own) {
    const height = own.height
    const room = wanted ?? height ?? pack.kinds[own.kind]?.height
    const device = applianceNamed(own.appliance, pack)
    let fronts = own.fronts.map((band, index) =>
      bandFront(band.kind, index < own.fronts.length - 1 && room !== undefined ? room * band.share : undefined, device))
    if (device && !fronts.some((f) => f.appliance === device) && pack.kinds[own.kind]?.front !== device) {
      const fixed = pack.appliance[device]
      if (fixed?.inlay) {
        fronts.unshift({ type: 'appliance', appliance: device })
        if (fronts.length === 1) fronts.push({ type: 'door' })
      } else if (!fronts.length) {
        fronts = [{ type: 'appliance', appliance: device }, ...((fixed?.height ?? 0) > 0 ? [{ type: 'door' as const }] : [])]
      }
    }
    return { kind: own.kind, width, height, depth: own.depth, fronts: fronts.length ? fronts : undefined, name: own.name }
  }
  return { kind: 'base', width, fronts: segmentFronts(segment, fits) }
}

function segmentFronts(segment: Segment, fits: Compartment[]): Front[] | undefined {
  if (fits.length) {
    return fits.map((fit): Front => {
      switch (fit.kind) {
        case 'drawer': return { type: 'drawers', count: Math.max(1, fit.count) }
        case 'shelves': return { type: 'door' }
        default: return { type: 'open' }
      }
    })
  }
  switch (segment.kind) {
    case 'plain': return undefined
    case 'door': return [{ type: 'door' }]
    case 'drawers': return [{ type: 'drawers', count: Math.max(1, segment.count) }]
    case 'sink': return [{ type: 'appliance', appliance: 'sink' }, { type: 'door' }]
    case 'dishwasher': return [{ type: 'appliance', appliance: 'dishwasher' }]
  }
}
