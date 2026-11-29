// Port of SegmentParser and PlanEngine (+Drawing, +Library): zone text -> KitchenSpec.
import {
  isDrawerCount, type Appliance, type Cabinet, type CabinetOverride, type Compartment, type Front, type FrontType, type KindSetup, type KitchenSetup, type KitchenSpec, type Part, type VariantHeights, type LibraryCabinet, type Segment, type Split, type Variant, type Zone, groupOf,
} from './model'
import type { CatalogueEntry } from './catalogue'
import { loadPacks } from './setup'
import { defaultShelves, generate, make, ownConstruction, ownHeights } from './kitchen'

const grouping = new Set(['.', ' ', ' ', "'"])
const separators = /[ \t\n\r,;]+/
const isDigit = (c: string) => c >= '0' && c <= '9'
const isLetter = (c: string) => /\p{L}/u.test(c)

/** The shorthand letters of the pack that carry a count, such as the drawers' `s`. */
const countedCodes = (): string[] => Object.entries(loadPacks().kitchen.shorthand).filter(([, v]) => v.counted).map(([k]) => k)

export function parseSegments(text: string): Segment[] {
  const segments: Segment[] = []
  const counted = countedCodes()
  for (const token of text.toLowerCase().split(separators).filter(Boolean)) {
    let end = 0
    while (end < token.length && (isDigit(token[end]) || grouping.has(token[end]))) end++
    const run = token.slice(0, end)
    const letters = [...token.slice(end)].filter(isLetter).join('')
    const digits = [...run].filter(isDigit).join('')
    if (!digits) continue
    const number = Number(digits)
    if (isDrawerCount(number, letters, counted) && segments.length) {
      segments[segments.length - 1].code = letters
      segments[segments.length - 1].count = number
    } else if (number > 0) {
      segments.push({ width: number, count: counted.includes(letters) ? 1 : 0, code: letters })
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

/** A type the user defined from a cabinet of a design: kept in the app, listed with the catalogue. */
export interface OwnType { id: string; name: string; kind: string; width: number; height?: number; depth?: number; fits: Compartment[] }

export function packLibrary(pack: KitchenSetup, types: CatalogueEntry[] = [], mine: OwnType[] = []): LibraryCabinet[] {
  const kinds = Object.keys(pack.kinds).flatMap((kind): LibraryCabinet[] => {
    const own = pack.kinds[kind]
    if (!own) return []
    const mount = own.mount === 'floor' ? (own.carries === true ? 'tall' : 'floor') : 'wall'
    return [{ id: 'pack/' + kind, name: own.name, code: code(kind), mount, width: Math.round(own.width), fronts: [], appliance: '', kind,
      group: pack.appliance[own.front] ? 'appliance' : groupOf(mount) }]
  })
  const base = pack.kinds[pack.defaultKind]
  const width = base ? Math.round(base.width) : undefined
  const devices = Object.keys(pack.appliance).flatMap((device): LibraryCabinet[] => {
    const own = pack.appliance[device]
    if (!own || Object.values(pack.kinds).some((k) => k.front === device)) return []
    return [{ id: 'pack/' + device, name: own.name, code: code(device), mount: 'floor', width, fronts: [], appliance: own.name, kind: pack.defaultKind, group: 'appliance' }]
  })
  const typed = types.flatMap((type, n): LibraryCabinet[] => {
    const own = pack.kinds[type.kind]
    if (!own) return []
    const mount = own.mount === 'floor' ? (own.carries === true ? 'tall' : 'floor') : 'wall'
    return [{ id: 'catalogue/' + type.id, name: type.name, code: typeCode(n), mount, width: type.width, height: type.height, fronts: type.fronts, appliance: '', kind: type.kind, group: type.group, tags: type.tags }]
  })
  const own = mine.flatMap((type, n): LibraryCabinet[] => {
    const kind = pack.kinds[type.kind]
    if (!kind) return []
    const mount = kind.mount === 'floor' ? (kind.carries === true ? 'tall' : 'floor') : 'wall'
    return [{ id: 'own/' + type.id, name: type.name, code: typeCode(n + types.length).replace(/^k/, 'x'), mount, width: type.width, height: type.height, depth: type.depth, fronts: [], appliance: '', kind: type.kind, group: groupOf(mount), fits: type.fits }]
  })
  return [...kinds, ...devices, ...typed, ...own]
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
  if (override.features) made.features = override.features
  if (override.materials) made.materials = override.materials
  if (override.frontHeights?.some((h) => h !== null && h !== undefined)) made.frontHeights = override.frontHeights.map((h) => h ?? undefined)
  // The hinge the user chose wins, also over the pair a wide door would get.
  if (override.hinge) {
    const fallback = make(pack.kinds[made.kind]?.front ?? '', pack)
    const stack = (made.fronts ?? (fallback ? [fallback] : [])).map((f) => ({ ...f }))
    for (const front of stack) if (front.type === 'door' || front.type === 'glass') front.side = override.hinge
    made.fronts = stack
  }
  return made
}

function applianceNamed(name: string, pack: KitchenSetup): Appliance | undefined {
  const wanted = name.trim().toLowerCase()
  if (!wanted) return undefined
  return Object.keys(pack.appliance).find((d) => d === wanted || pack.appliance[d]?.name.toLowerCase() === wanted)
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
    // Fächer the user (or a template) set on a cabinet of this type win over the type's own fronts.
    const own_fits = fits.length ? fits : own.fits ?? []
    const set = own_fits.length ? segmentFronts(segment, own_fits, pack) : undefined
    return { kind: own.kind, width, height, depth: own.depth, fronts: set ?? (fronts.length ? fronts : undefined), name: own.name, tags: own.tags }
  }
  return { kind: pack.defaultKind, width, fronts: segmentFronts(segment, fits, pack) }
}

function segmentFronts(segment: Segment, fits: Compartment[], pack: KitchenSetup): Front[] | undefined {
  if (fits.length) {
    return fits.map((fit): Front => {
      const height = fit.height && fit.height > 0 ? fit.height : undefined
      switch (fit.kind) {
        case 'drawer': return { type: 'drawers', count: Math.max(1, fit.count), height }
        case 'shelves': case 'panel': return { type: 'door', height }
        case 'appliance': return fit.appliance && pack.appliance[fit.appliance] ? { type: 'appliance', appliance: fit.appliance, height } : { type: 'open', height }
        default: return { type: 'open', height }
      }
    })
  }
  const short = pack.shorthand[segment.code]
  if (!short) return undefined
  return short.fronts.map((front) => (short.counted && front.type === 'drawers' ? { ...front, count: Math.max(1, segment.count) } : { ...front }))
}
