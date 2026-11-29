// Port of DrawsState+Edits and SegmentParser.groups/replacingWidth. Edits work on the stored JSON of a work file,
// so fields this app does not know stay as they came. Every value the user types carries origin "typed".
import { loadPacks } from './setup'
import { constructionKeys, isDrawerCount, positiveKeys, type CabinetKind, type CompartmentKind, type HingeSide, type LibraryCabinet, type OwnKey, type Split } from './model'

export type RawVariant = Record<string, any>
type RawZone = Record<string, any>
type RawOverride = Record<string, any>
type RawFit = { kind: CompartmentKind; count: number; height?: number; appliance?: string; article?: unknown; niche?: { width?: number; height?: number }; system?: string }

const separates = (c: string) => /[\s,;]/.test(c)
const grouping = new Set(['.', ' ', ' ', "'"])
const author = 'typed'

const numberRun = (token: string) => {
  let run = ''
  for (const c of token) { if (/\d/.test(c) || grouping.has(c)) run += c; else break }
  return run
}
const runNumber = (run: string) => {
  const digits = run.replace(/\D/g, '')
  return digits ? Number(digits) : undefined
}
const lettersOf = (token: string, run: string) => [...token.slice(run.length).toLowerCase()].filter((c) => /\p{L}/u.test(c)).join('')
const counted = () => Object.entries(loadPacks().kitchen.shorthand).filter(([, v]) => v.counted).map(([k]) => k)
/** Whether a token opens a cabinet: a width above zero, unless it is the drawer count `3s` of the cabinet before it. */
const opensGroup = (token: string, found: number) => {
  const run = numberRun(token), n = runNumber(run)
  return n !== undefined && n > 0 && !(found > 0 && isDrawerCount(n, lettersOf(token, run), counted()))
}

function tokens(text: string) {
  return text.split('').reduce<string[]>((out, c, i, all) => {
    if (separates(c)) return out
    if (i === 0 || separates(all[i - 1])) out.push(c); else out[out.length - 1] += c
    return out
  }, [])
}

export function groups(text: string): { lead: string; groups: string[] } {
  const lead: string[] = [], found: string[][] = []
  for (const token of tokens(text)) {
    if (opensGroup(token, found.length)) found.push([token])
    else if (!found.length) lead.push(token)
    else found[found.length - 1].push(token)
  }
  return { lead: lead.join(' '), groups: found.map((g) => g.join(' ')) }
}

const joined = (lead: string, parts: string[]) => [lead, ...parts].filter(Boolean).join(' ')

function replacingWidth(text: string, index: number, width: number): string {
  let found = -1, cursor = 0
  while (cursor < text.length) {
    if (separates(text[cursor])) { cursor++; continue }
    const start = cursor
    while (cursor < text.length && !separates(text[cursor])) cursor++
    const token = text.slice(start, cursor)
    if (!opensGroup(token, found + 1)) continue
    const run = numberRun(token)
    found++
    if (found === index) return text.slice(0, start) + String(width) + text.slice(start + run.length)
  }
  return text
}

const emptyOverride = (o: RawOverride | undefined) => !o || Object.keys(o).every((key) => o[key] === undefined || (key === 'origin' && !Object.keys(o.origin ?? {}).length))
function trimmed<T>(values: T[], empty: (value: T) => boolean): T[] {
  const out = [...values]
  while (out.length && empty(out[out.length - 1])) out.pop()
  return out
}
const clean = (o: RawOverride): RawOverride => Object.fromEntries(Object.entries(o).filter(([key, value]) =>
  value !== undefined && !(key === 'origin' && !Object.keys(value ?? {}).length)))

export function splitName(split: Split): string {
  switch (split.t) {
    case 'drawers': return 'drawers' + split.n
    case 'appliance': return split.a
    default: return split.t
  }
}

// MARK: Variant and zone changes

/** The zones of a stored variant. An older file keeps its cabinets as `segments` on the variant: that is one zone, read the way decodeVariant reads it. */
export function zonesOf(variant: RawVariant): RawZone[] {
  if (Array.isArray(variant.zones) && variant.zones.length) return variant.zones
  if (typeof variant.segments === 'string') return [{ id: crypto.randomUUID().toUpperCase(), name: '', segments: variant.segments, compartments: [], overrides: [] }]
  return Array.isArray(variant.zones) ? variant.zones : []
}

/** The variant with its zones in `zones`; the old `segments` text now lives in the zone. */
function withZones(variant: RawVariant, zones: RawZone[]): RawVariant {
  const { segments: _moved, ...rest } = variant
  return { ...rest, zones }
}

function withZone(variants: RawVariant[], v: number, z: number, edit: (zone: RawZone) => RawZone): RawVariant[] {
  return variants.map((variant, i) => i !== v ? variant : withZones(variant, zonesOf(variant).map((zone: RawZone, k: number) => k === z ? edit({ ...zone }) : zone)))
}

export function setStage(variants: RawVariant[], v: number, stage: string) {
  return variants.map((variant, i) => (i === v ? { ...variant, stage } : variant))
}

/** Joins a zone to the one before it round a corner, or lets it stand alone again. */
export function setJoin(variants: RawVariant[], v: number, z: number, join: boolean) {
  return unless(variants, withZone(variants, v, z, (zone) => {
    const { join: _drop, ...rest } = zone
    return join ? { ...rest, join: true } : rest
  }), v)
}

/** The revision or the drafter the title block of the plan shows. */
export function setPlanFact(variants: RawVariant[], v: number, key: 'revision' | 'drafter', value: string) {
  return unless(variants, variants.map((variant, i) => {
    if (i !== v) return variant
    const plan = { ...(variant.plan ?? {}) }
    if (value) plan[key] = value; else delete plan[key]
    const { plan: _drop, ...rest } = variant
    return Object.keys(plan).length ? { ...rest, plan } : rest
  }), v)
}

/** A new zone from a template: its cabinets with their Fächer and measures, as stored. */
export function addZoneFrom(variants: RawVariant[], v: number, zone: RawZone) {
  return variants.map((variant, i) => (i === v ? withZones(variant, [...zonesOf(variant), zone]) : variant))
}

export function addZone(variants: RawVariant[], v: number) {
  return variants.map((variant, i) => (i === v
    ? withZones(variant, [...zonesOf(variant), { id: crypto.randomUUID().toUpperCase(), name: '', segments: '', compartments: [], overrides: [] }])
    : variant))
}

export function removeZone(variants: RawVariant[], v: number, z: number) {
  return variants.map((variant, i) => (i === v && zonesOf(variant).length > 1 ? withZones(variant, zonesOf(variant).filter((_: unknown, k: number) => k !== z)) : variant))
}

const key = (group: string) => tokens(group.toLowerCase())[0] ?? ''

/** SegmentParser.origins: for every new group the old group it came from, matched over the longest common run of keys. */
function origins(old: string, text: string): (number | undefined)[] {
  const before = groups(old).groups.map(key), after = groups(text).groups.map(key)
  const n = before.length, m = after.length
  const length = Array.from({ length: n + 1 }, () => new Array<number>(m + 1).fill(0))
  for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--) {
    length[i][j] = before[i] === after[j] ? length[i + 1][j + 1] + 1 : Math.max(length[i + 1][j], length[i][j + 1])
  }
  const pairs: [number, number][] = []
  for (let i = 0, j = 0; i < n && j < m;) {
    if (before[i] === after[j]) { pairs.push([i, j]); i++; j++ } else if (length[i + 1][j] >= length[i][j + 1]) i++; else j++
  }
  const kept = [...pairs.map((p) => p[0]), n], placed = [...pairs.map((p) => p[1]), m]
  const found: (number | undefined)[] = new Array(m).fill(undefined)
  let start = { old: 0, new: 0 }
  kept.forEach((o, k) => {
    const w = placed[k]
    for (let step = 0; step < Math.min(o - start.old, w - start.new); step++) found[start.new + step] = start.old + step
    if (w < m) found[w] = o
    start = { old: o + 1, new: w + 1 }
  })
  return found
}

/** Zone.retype and replaceSegments: compartments and overrides follow their groups; a width that changed at its place is marked typed. */
export function retype(variants: RawVariant[], v: number, z: number, text: string) {
  return withZone(variants, v, z, (zone) => {
    const from = origins(zone.segments ?? '', text)
    const fits: RawFit[][] = zone.compartments ?? [], overrides: RawOverride[] = zone.overrides ?? []
    const was = groups(zone.segments ?? '').groups.map(widthOf), now = groups(text).groups.map(widthOf)
    const nextOverrides = from.map((o, index) => {
      const kept: RawOverride = o !== undefined ? { ...(overrides[o] ?? {}) } : {}
      if (was[index] === undefined || was[index] !== now[index]) kept.origin = { ...(kept.origin ?? {}), width: author }
      return clean(kept)
    })
    return {
      ...zone, segments: text,
      compartments: trimmed(from.map((o) => (o !== undefined ? fits[o] ?? [] : [])), (f) => !f.length),
      overrides: trimmed(nextOverrides, emptyOverride),
    }
  })
}

const widthOf = (group: string | undefined) => (group ? runNumber(numberRun(group)) : undefined)

export function setWidth(variants: RawVariant[], v: number, z: number, index: number, width: number) {
  if (!allowed('width', width)) return variants
  return withZone(variants, v, z, (zone) => {
    const overrides = [...(zone.overrides ?? [])]
    while (overrides.length <= index) overrides.push({})
    overrides[index] = { ...overrides[index], origin: { ...(overrides[index].origin ?? {}), width: author } }
    return { ...zone, segments: replacingWidth(zone.segments ?? '', index, width), overrides }
  })
}

interface Piece { token: string; fits: RawFit[]; override: RawOverride }

function reshape(variants: RawVariant[], v: number, z: number, edit: (pieces: Piece[]) => number | undefined): { variants: RawVariant[]; selected?: number } {
  let selected: number | undefined
  const next = withZone(variants, v, z, (zone) => {
    const parts = groups(zone.segments ?? '')
    const pieces = parts.groups.map((token, i) => ({ token, fits: (zone.compartments ?? [])[i] ?? [], override: (zone.overrides ?? [])[i] ?? {} }))
    selected = edit(pieces)
    if (selected === undefined) return zone
    return {
      ...zone, segments: joined(parts.lead, pieces.map((p) => p.token)),
      compartments: trimmed(pieces.map((p) => p.fits), (f) => !f.length),
      overrides: trimmed(pieces.map((p) => p.override), emptyOverride),
    }
  })
  return { variants: selected === undefined ? variants : next, selected }
}

export function insertCabinet(variants: RawVariant[], v: number, z: number, at: number, width: number, cabinet?: LibraryCabinet, kind?: CabinetKind) {
  if (!allowed('width', width)) return { variants }
  const code = cabinet?.code ?? ''
  const override = clean({ kind, origin: { width: author } })
  return reshape(variants, v, z, (pieces) => {
    const index = Math.min(Math.max(at, 0), pieces.length)
    pieces.splice(index, 0, { token: String(width) + code, fits: [], override })
    return index
  })
}

export function duplicateCabinet(variants: RawVariant[], v: number, z: number, index: number) {
  return reshape(variants, v, z, (pieces) => {
    if (!pieces[index]) return undefined
    pieces.splice(index + 1, 0, { ...pieces[index] })
    return index + 1
  })
}

/** Moves a cabinet one place earlier (`-1`) or later (`1`) in its zone; its Fächer and measures go with it. */
export function moveCabinet(variants: RawVariant[], v: number, z: number, index: number, by: number) {
  return reshape(variants, v, z, (pieces) => {
    const to = index + by
    if (!pieces[index] || to < 0 || to >= pieces.length) return undefined
    const [piece] = pieces.splice(index, 1)
    pieces.splice(to, 0, piece)
    return to
  })
}

export function setZoneName(variants: RawVariant[], v: number, z: number, name: string) {
  return unless(variants, withZone(variants, v, z, (zone) => ({ ...zone, name })), v)
}

export function removeCabinet(variants: RawVariant[], v: number, z: number, index: number) {
  return reshape(variants, v, z, (pieces) => {
    if (!pieces[index]) return undefined
    pieces.splice(index, 1)
    return Math.max(0, Math.min(index, pieces.length - 1))
  })
}

/** A change that changes nothing hands back the very same array, so it makes no undo step. */
const unless = (variants: RawVariant[], next: RawVariant[], v: number) => (JSON.stringify(next[v]) === JSON.stringify(variants[v]) ? variants : next)

function tailor(variants: RawVariant[], v: number, z: number, index: number, clearsFits: boolean, edit: (o: RawOverride) => RawOverride) {
  return unless(variants, withZone(variants, v, z, (zone) => {
    const overrides = [...(zone.overrides ?? [])]
    while (overrides.length <= index) overrides.push({})
    overrides[index] = clean(edit({ ...overrides[index] }))
    let compartments = zone.compartments ?? []
    if (clearsFits && compartments[index]) {
      compartments = compartments.map((f: RawFit[], k: number) => (k === index ? [] : f))
      compartments = trimmed(compartments, (f: RawFit[]) => !f.length)
    }
    return { ...zone, overrides: trimmed(overrides, emptyOverride), compartments }
  }), v)
}

const keepWidthOrigin = (o: RawOverride): Record<string, string> => (o.origin?.width ? { width: String(o.origin.width) } : {})

/** stockKind is the kind the segment has without override; choosing it again drops the override. */
export function setType(variants: RawVariant[], v: number, z: number, index: number, kind: CabinetKind, stockKind: CabinetKind) {
  return tailor(variants, v, z, index, true, (o) => {
    const origin: Record<string, string> = keepWidthOrigin(o)
    if (kind !== stockKind) origin.kind = author
    return { kind: kind === stockKind ? undefined : kind, origin }
  })
}

export function setSplit(variants: RawVariant[], v: number, z: number, index: number, split: Split | undefined) {
  return tailor(variants, v, z, index, true, (o) => ({ ...o, split: split ? splitName(split) : undefined, hinge: undefined, frontHeights: undefined }))
}

export function setHinge(variants: RawVariant[], v: number, z: number, index: number, hinge: HingeSide) {
  return tailor(variants, v, z, index, false, (o) => ({ ...o, hinge }))
}

export function setMeasure(variants: RawVariant[], v: number, z: number, index: number, key: 'height' | 'depth', value: number | undefined) {
  if (value !== undefined && !allowed(key, value)) return variants
  return tailor(variants, v, z, index, false, (o) => {
    const kept = value && value > 0 ? Math.max(1, Math.round(value)) : undefined
    const origin = { ...(o.origin ?? {}) }
    if (kept === undefined) delete origin[key]; else origin[key] = author
    return { ...o, [key]: kept, origin }
  })
}

/** Whether a typed measure can be drawn: above 0, or 0 where it means none (plinth, worktop, groove). There is no other bound. */
const needsMore = new Set<string>(['width', 'height', 'depth', 'frontHeight', ...positiveKeys])
export const isPositive = (key: string) => needsMore.has(key)
export const allowed = (key: string, value: number) => Number.isFinite(value) && (isPositive(key) ? value > 0 : value >= 0)

/** The height a typed front takes, in mm, for one front of the cabinet in the order it is drawn; empty puts the pack's share back. */
export function setFrontHeight(variants: RawVariant[], v: number, z: number, index: number, leaf: number, value: number | undefined) {
  if (value !== undefined && !(Number.isFinite(value) && value > 0)) return variants
  return tailor(variants, v, z, index, false, (o) => {
    const list: (number | null)[] = [...(o.frontHeights ?? [])]
    while (list.length <= leaf) list.push(null)
    list[leaf] = value === undefined ? null : Math.round(value)
    while (list.length && list[list.length - 1] === null) list.pop()
    return { ...o, frontHeights: list.length ? list : undefined }
  })
}

/** Shelf count of one cabinet, from 0 up; stored as `shelves` in the override. The count the height would give stores nothing. */
export function setShelves(variants: RawVariant[], v: number, z: number, index: number, count: number, fallback: number) {
  return tailor(variants, v, z, index, false, (o) => {
    const origin = { ...(o.origin ?? {}) }
    if (count === fallback) {
      delete origin.shelves
      return { ...o, shelves: undefined, origin }
    }
    return { ...o, shelves: Math.max(0, Math.round(count)), origin: { ...origin, shelves: author } }
  })
}

/** One of the values a variant carries itself: a kitchen height (Sockel, Korpushöhe, Arbeitsplatte) or a construction value; empty puts the pack's value back. */
export type OwnKeyName = OwnKey

export function setOwn(variants: RawVariant[], v: number, key: OwnKey, value: number | undefined) {
  if (value !== undefined && !allowed(key, value)) return variants
  const field = (constructionKeys as readonly string[]).includes(key) ? 'construction' : 'heights'
  return unless(variants, variants.map((variant, i) => {
    if (i !== v) return variant
    const own = { ...(variant[field] ?? {}) }
    const origin = { ...(own.origin ?? {}) }
    if (value === undefined) { delete own[key]; delete origin[key] } else { own[key] = field === 'heights' ? Math.round(value) : value; origin[key] = author }
    delete own.origin
    const keep = Object.keys(own).length > 0
    const { [field]: _drop, ...rest } = variant
    return keep ? { ...rest, [field]: { ...own, origin } } : rest
  }), v)
}

/** A feature of the whole kitchen (grip, front style, plinth, edge); `undefined` puts the pack's start back. */
export function setFeature(variants: RawVariant[], v: number, key: 'grip' | 'style' | 'plinth' | 'edge', value: string | boolean | undefined) {
  return unless(variants, variants.map((variant, i) => {
    if (i !== v) return variant
    const features = { ...(variant.features ?? {}) }
    if (value === undefined) delete features[key]; else features[key] = value
    const { features: _drop, ...rest } = variant
    return Object.keys(features).length ? { ...rest, features } : rest
  }), v)
}

/** The material of a part for the whole kitchen (front, carcass, worktop, plinth); `undefined` puts the pack's back. Typing a plinth material ends "plinth like front". */
export function setMaterial(variants: RawVariant[], v: number, part: 'front' | 'carcass' | 'worktop' | 'plinth', value: string | undefined) {
  return unless(variants, variants.map((variant, i) => {
    if (i !== v) return variant
    const materials = { ...(variant.materials ?? {}) }
    if (value === undefined) delete materials[part]; else materials[part] = value
    return { ...variant, materials, ...(part === 'plinth' && value !== undefined ? { plinthLikeFront: false } : {}) }
  }), v)
}

/** The look of one cabinet's fronts (grip, style, plinth, edge); `undefined` lets it follow the kitchen again. */
export function setCabinetFeature(variants: RawVariant[], v: number, z: number, index: number, key: 'grip' | 'style' | 'plinth' | 'edge', value: string | boolean | undefined) {
  return tailor(variants, v, z, index, false, (o) => {
    const features = { ...(o.features ?? {}) }
    if (value === undefined) delete features[key]; else features[key] = value
    return { ...o, features: Object.keys(features).length ? features : undefined }
  })
}

/** The front material of one cabinet; `undefined` lets it follow the kitchen again. */
export function setCabinetMaterial(variants: RawVariant[], v: number, z: number, index: number, value: string | undefined) {
  return tailor(variants, v, z, index, false, (o) => ({ ...o, materials: value ? { ...(o.materials ?? {}), front: value } : undefined }))
}

export function resetCabinet(variants: RawVariant[], v: number, z: number, index: number) {
  return tailor(variants, v, z, index, true, (o) => ({ origin: keepWidthOrigin(o) }))
}

function fit(variants: RawVariant[], v: number, z: number, index: number, edit: (fits: RawFit[]) => RawFit[]) {
  return withZone(variants, v, z, (zone) => {
    const compartments: RawFit[][] = [...(zone.compartments ?? [])]
    while (compartments.length <= index) compartments.push([])
    compartments[index] = edit([...compartments[index]])
    const overrides = [...(zone.overrides ?? [])]
    if (overrides[index]) overrides[index] = clean({ ...overrides[index], split: undefined, frontHeights: undefined })
    return { ...zone, compartments: trimmed(compartments, (f) => !f.length), overrides: trimmed(overrides, emptyOverride) }
  })
}

export const addCompartment = (variants: RawVariant[], v: number, z: number, index: number, kind: CompartmentKind, appliance?: string) =>
  fit(variants, v, z, index, (fits) => [...fits, { kind, count: 1, ...(appliance ? { appliance } : {}) }])
/** The height of one Fach in mm; empty lets it share what the others leave. */
export const setFitHeight = (variants: RawVariant[], v: number, z: number, index: number, position: number, value: number | undefined) =>
  value !== undefined && !(Number.isFinite(value) && value > 0)
    ? variants
    : fit(variants, v, z, index, (fits) => fits.map((f, k) => {
        if (k !== position) return f
        const { height: _drop, ...rest } = f
        return value === undefined ? rest : { ...rest, height: Math.round(value) }
      }))
/** The drawer system of a drawer Fach; `undefined` leaves it to the pack. */
export const setFitSystem = (variants: RawVariant[], v: number, z: number, index: number, position: number, system: string | undefined) =>
  fit(variants, v, z, index, (fits) => fits.map((f, k) => {
    if (k !== position) return f
    const { system: _drop, ...rest } = f
    return system ? { ...rest, system } : rest
  }))
/** The article an appliance Fach holds, from a catalogue; `undefined` takes it away. */
export const setFitArticle = (variants: RawVariant[], v: number, z: number, index: number, position: number, article: { dataset: string; id: string; name: string } | undefined) =>
  fit(variants, v, z, index, (fits) => fits.map((f, k) => {
    if (k !== position) return f
    const { article: _drop, ...rest } = f
    return article ? { ...rest, article } : rest
  }))
/** The niche width or height an appliance stands in, in mm; empty takes it away. */
export const setFitNiche = (variants: RawVariant[], v: number, z: number, index: number, position: number, key: 'width' | 'height', value: number | undefined) =>
  value !== undefined && !(Number.isFinite(value) && value > 0)
    ? variants
    : fit(variants, v, z, index, (fits) => fits.map((f, k) => {
        if (k !== position) return f
        const niche = { ...(f.niche ?? {}) }
        if (value === undefined) delete niche[key]; else niche[key] = Math.round(value)
        const { niche: _drop, ...rest } = f
        return Object.keys(niche).length ? { ...rest, niche } : rest
      }))

/** Which appliance of the pack a Fach holds. */
export const setFitAppliance = (variants: RawVariant[], v: number, z: number, index: number, position: number, appliance: string) =>
  fit(variants, v, z, index, (fits) => fits.map((f, k) => (k === position ? { ...f, appliance } : f)))
export const removeCompartment = (variants: RawVariant[], v: number, z: number, index: number, position: number) =>
  fit(variants, v, z, index, (fits) => fits.filter((_, k) => k !== position))
export const stepCompartment = (variants: RawVariant[], v: number, z: number, index: number, position: number, delta: number) =>
  fit(variants, v, z, index, (fits) => fits.map((f, k) => (k === position ? { ...f, count: Math.max(1, f.count + delta) } : f)))
