// Port of DrawsState+Edits and SegmentParser.groups/replacingWidth. Edits work on the stored JSON of a work file,
// so fields this app does not know stay as they came. Every value the user types carries origin "typed".
import type { CabinetKind, CompartmentKind, HingeSide, LibraryCabinet, Split } from './model'

export type RawVariant = Record<string, any>
type RawZone = Record<string, any>
type RawOverride = Record<string, any>
type RawFit = { kind: CompartmentKind; count: number }

const segmentMinimum = 100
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
    const n = runNumber(numberRun(token))
    if (n !== undefined && n >= segmentMinimum) found.push([token])
    else if (!found.length) lead.push(token)
    else found[found.length - 1].push(token)
  }
  return { lead: lead.join(' '), groups: found.map((g) => g.join(' ')) }
}

const joined = (lead: string, parts: string[]) => [lead, ...parts].filter(Boolean).join(' ')

export function replacingWidth(text: string, index: number, width: number): string {
  let found = -1, cursor = 0
  while (cursor < text.length) {
    if (separates(text[cursor])) { cursor++; continue }
    const start = cursor
    while (cursor < text.length && !separates(text[cursor])) cursor++
    const run = numberRun(text.slice(start, cursor))
    const n = runNumber(run)
    if (n === undefined || n < segmentMinimum) continue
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

function withZone(variants: RawVariant[], v: number, z: number, edit: (zone: RawZone) => RawZone): RawVariant[] {
  return variants.map((variant, i) => i !== v ? variant : { ...variant, zones: (variant.zones ?? []).map((zone: RawZone, k: number) => k === z ? edit({ ...zone }) : zone) })
}

export function setStage(variants: RawVariant[], v: number, stage: string) {
  return variants.map((variant, i) => (i === v ? { ...variant, stage } : variant))
}

export function addZone(variants: RawVariant[], v: number) {
  return variants.map((variant, i) => (i === v
    ? { ...variant, zones: [...(variant.zones ?? []), { id: crypto.randomUUID().toUpperCase(), name: '', segments: '', compartments: [], overrides: [] }] }
    : variant))
}

export function removeZone(variants: RawVariant[], v: number, z: number) {
  return variants.map((variant, i) => (i === v && (variant.zones ?? []).length > 1 ? { ...variant, zones: variant.zones.filter((_: unknown, k: number) => k !== z) } : variant))
}

export function renameZone(variants: RawVariant[], v: number, z: number, name: string) {
  return withZone(variants, v, z, (zone) => ({ ...zone, name }))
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
  if (!(Number.isFinite(width) && width >= least.width)) return variants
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
  if (width < segmentMinimum) return { variants }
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

export function removeCabinet(variants: RawVariant[], v: number, z: number, index: number) {
  return reshape(variants, v, z, (pieces) => {
    if (!pieces[index]) return undefined
    pieces.splice(index, 1)
    return Math.max(0, Math.min(index, pieces.length - 1))
  })
}

export function moveCabinet(variants: RawVariant[], v: number, z: number, from: number, to: number) {
  return reshape(variants, v, z, (pieces) => {
    if (!pieces[from] || from === to) return undefined
    const target = Math.min(Math.max(to, 0), pieces.length - 1)
    const [piece] = pieces.splice(from, 1)
    pieces.splice(target, 0, piece)
    return target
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
  return tailor(variants, v, z, index, true, (o) => ({ ...o, split: split ? splitName(split) : undefined, hinge: undefined }))
}

export function setHinge(variants: RawVariant[], v: number, z: number, index: number, hinge: HingeSide) {
  return tailor(variants, v, z, index, false, (o) => ({ ...o, hinge }))
}

export function setMeasure(variants: RawVariant[], v: number, z: number, index: number, key: 'height' | 'depth', value: number | undefined) {
  if (value !== undefined && !(Number.isFinite(value) && value >= least[key])) return variants
  return tailor(variants, v, z, index, false, (o) => {
    const kept = value && value > 0 ? Math.round(value) : undefined
    const origin = { ...(o.origin ?? {}) }
    if (kept === undefined) delete origin[key]; else origin[key] = author
    return { ...o, [key]: kept, origin }
  })
}

/** The least a typed measure may be, in mm. Plinth and worktop may be 0 (none); there are no upper bounds. */
export const least = { width: segmentMinimum, height: 1, depth: 1, plinth: 0, carcass: 1, worktop: 0 } as const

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

/** One of the kitchen heights of a variant (Sockel, Korpushöhe, Arbeitsplatte); empty puts the pack's value back. */
export function setHeight(variants: RawVariant[], v: number, key: 'plinth' | 'carcass' | 'worktop', value: number | undefined) {
  if (value !== undefined && !(Number.isFinite(value) && value >= least[key])) return variants
  return unless(variants, variants.map((variant, i) => {
    if (i !== v) return variant
    const heights = { ...(variant.heights ?? {}) }
    const origin = { ...(heights.origin ?? {}) }
    if (value === undefined) { delete heights[key]; delete origin[key] } else { heights[key] = Math.round(value); origin[key] = author }
    delete heights.origin
    const keep = Object.keys(heights).length > 0
    const { heights: _drop, ...rest } = variant
    return keep ? { ...rest, heights: { ...heights, origin } } : rest
  }), v)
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
    if (overrides[index]) overrides[index] = clean({ ...overrides[index], split: undefined })
    return { ...zone, compartments: trimmed(compartments, (f) => !f.length), overrides: trimmed(overrides, emptyOverride) }
  })
}

export const addCompartment = (variants: RawVariant[], v: number, z: number, index: number, kind: CompartmentKind) =>
  fit(variants, v, z, index, (fits) => [...fits, { kind, count: 1 }])
export const removeCompartment = (variants: RawVariant[], v: number, z: number, index: number, position: number) =>
  fit(variants, v, z, index, (fits) => fits.filter((_, k) => k !== position))
export const stepCompartment = (variants: RawVariant[], v: number, z: number, index: number, position: number, delta: number) =>
  fit(variants, v, z, index, (fits) => fits.map((f, k) => (k === position ? { ...f, count: Math.max(1, f.count + delta) } : f)))
