// Free text to components: numbers the German way, the material words of the pack's lexicon, and the request's kitchen, run, island, drawers and scope.
// Every word and unit comes from the pack. What the text says is taken as written: a size the pack finds unusual gets a hint, never a different number.
import { measure, note } from './notes'
import type { Pack } from './pack'
import { emptyScope, makeComponent, type Component, type Input, type Scope } from './types'

/** A number as people write it: "1.234,56 €", "12,5", "7.5", "99 EUR". */
export function decimal(input: string): number | undefined {
  const trimmed = input.trim()
  if (!trimmed) return undefined
  const bare = trimmed.replaceAll('€', '').replace(/EUR/gi, '').trim()
  const normalized = bare.includes(',') ? bare.replaceAll('.', '').replaceAll(',', '.') : bare
  const found = /^[+-]?(\d+\.?\d*|\.\d+)/.exec(normalized)
  return found ? Number(found[0]) : undefined
}

const letters = '[\\p{L}\\p{N}_]'
/** ICU's word end: the next character is not a letter or digit. JS's \b knows ASCII only. */
const end = `(?![\\p{L}\\p{N}_])`
const escape = (word: string) => word.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replaceAll(' ', '\\s+')
const either = (list: string[]) => list.map(escape).join('|')
const NUMBER = '([0-9]+(?:[,.][0-9]+)?)'

// ---------------------------------------------------------------------------------------------------------------------------------- lexicon

type Hit = { canonical: string; category: string; emit?: string }
type Item = { surface: string[]; entry: number; boundary: boolean }
const isLetter = (character: string | undefined) => character !== undefined && /\p{L}/u.test(character)

/** The material words of the pack: longest surface first, a short one only as a whole word, each match used up once. */
export function lexicon(pack: Pack) {
  const entries = pack.lexicon.entries
  const items: Item[] = []
  entries.forEach((entry, position) => entry.surfaces.forEach((surface) => { const chars = Array.from(surface); items.push({ surface: chars, entry: position, boundary: chars.length <= 3 }) }))
  const index = items.map((item, offset) => ({ item, offset })).sort((a, b) => (a.item.surface.length !== b.item.surface.length ? b.item.surface.length - a.item.surface.length : a.offset - b.offset)).map((x) => x.item)
  const worktop = new Set(pack.lexicon.worktopCategories)

  const edge = (chars: string[], at: number) => at < 0 || at >= chars.length || !isLetter(chars[at])
  const find = (pattern: string[], chars: string[], used: boolean[], boundary: boolean): number | undefined => {
    const n = chars.length, m = pattern.length
    if (m === 0 || m > n) return undefined
    for (let i = 0; i <= n - m; i++) {
      let ok = true
      for (let k = 0; k < m; k++) if (used[i + k] || chars[i + k] !== pattern[k]) { ok = false; break }
      if (ok && boundary && !(edge(chars, i - 1) && edge(chars, i + m))) ok = false
      if (ok) return i
    }
    return undefined
  }
  const hits = (raw: string): Hit[] => {
    let text = raw.toLowerCase()
    for (const rewrite of pack.lexicon.rewrites) text = text.replaceAll(rewrite.from, rewrite.to)
    const chars = Array.from(text)
    const used = new Array<boolean>(chars.length).fill(false)
    const found: Hit[] = []
    const seen = new Set<string>()
    for (const item of index) {
      const at = find(item.surface, chars, used, item.boundary)
      if (at === undefined) continue
      for (let j = at; j < at + item.surface.length; j++) used[j] = true
      const entry = entries[item.entry]
      const key = entry.canonical + '|' + entry.category
      if (!seen.has(key)) { seen.add(key); found.push({ canonical: entry.canonical, category: entry.category, emit: entry.emit }) }
    }
    return found
  }
  return {
    hits,
    materials: (text: string) => [...new Set(hits(text).flatMap((hit) => (hit.emit ? [hit.emit] : [])))],
    mentionsWorktopSurface: (text: string) => hits(text).some((hit) => worktop.has(hit.category)),
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- request

type Dimensions = { width: number; height?: number; depth?: number }

export function requestParser(pack: Pack) {
  const words = pack.request
  const lex = lexicon(pack)
  const mentions = (text: string, list: string[]) => list.some((word) => text.includes(word))
  const regex = (pattern: string) => new RegExp(pattern, 'giu')
  const matches = (pattern: string, text: string) => [...text.matchAll(regex(pattern))].map((m) => ({ index: m.index ?? 0, group: m[1] }))
  const firstNumber = (patterns: string[], text: string) => {
    for (const pattern of patterns) { const found = matches(pattern, text)[0]; const value = found && decimal(found.group); if (value !== undefined) return value }
    return undefined
  }

  const parseRun = (lower: string) => {
    const patterns: string[] = []
    if (words.runUnits.length) patterns.push(`${NUMBER}\\s*(?:${either(words.runUnits)})${end}`)
    if (words.lengthUnits.length) {
      const length = `${NUMBER}\\s*(?:${either(words.lengthUnits)})`
      if (words.runWords.length) patterns.push(`${length}\\s+(?:${either(words.runWords)})`)
      if (words.runSuffixes.length) patterns.push(`${length}\\s+(?:${letters}+)?(?:${either(words.runSuffixes)})${end}`)
    }
    return firstNumber(patterns, lower)
  }
  const parseBaseUnitWidth = (lower: string): number | undefined => {
    const short = words.singleUnitShort
    const mentionsShort = !!short && (lower.startsWith(short + ' ') || lower.includes(' ' + short + ' '))
    if (!(mentions(lower, words.singleUnitWords) || mentionsShort)) return undefined
    const patterns: string[] = []
    if (words.singleUnitWords.length) patterns.push(`${NUMBER}\\s*cm\\s+(?:[\\p{L}-]+\\s+){0,2}${either([words.singleUnitWords[0]])}`)
    patterns.push(`${NUMBER}\\s*cm`)
    const centimeters = firstNumber(patterns, lower)
    return centimeters === undefined ? pack.cost.cabinetWidthM : centimeters / 100
  }
  const parseArea = (lower: string) => (words.areaUnits.length ? firstNumber([`${NUMBER}\\s*(?:${either(words.areaUnits)})${end}`], lower) : undefined)
  const parseDrawerCount = (lower: string): number => {
    const counts = either(Object.keys(words.numberWords).sort((a, b) => b.length - a.length))
    let total = 0
    const counted = new Set<number>()
    for (const word of words.drawerWords) {
      const pattern = `([0-9]+${counts ? '|' + counts : ''})\\s+(?:[\\p{L}-]+\\s+){0,2}[\\p{L}-]*${either([word])}${end}`
      for (const found of matches(pattern, lower)) {
        if (counted.has(found.index)) continue
        counted.add(found.index)
        total += Number(found.group) || words.numberWords[found.group] || 0
      }
    }
    return total
  }
  const parseDimension = (marker: string, lower: string): Dimensions | undefined => {
    const at = marker ? lower.indexOf(marker) : -1
    const area = at >= 0 ? lower.slice(at) : lower
    const found = new RegExp(`${NUMBER}\\s*x\\s*${NUMBER}(?:\\s*x\\s*${NUMBER})?\\s*m?`, 'iu').exec(area)
    if (!found) return undefined
    return { width: decimal(found[1]) ?? 0, height: decimal(found[2]), depth: found[3] === undefined ? undefined : decimal(found[3]) }
  }
  const parseScope = (lower: string): Scope => {
    const scope = emptyScope()
    scope.includesDelivery = mentions(lower, words.deliveryWords) && !mentions(lower, words.withoutDelivery)
    scope.includesInstallation = mentions(lower, words.installationWords) && !mentions(lower, words.withoutInstallation)
    scope.excludesAppliances = mentions(lower, words.withoutAppliances)
    scope.excludesWorktop = mentions(lower, words.withoutWorktop)
    scope.excludesStone = mentions(lower, words.withoutStone)
    if (scope.excludesAppliances) scope.notes.push(note('estimate.scope.appliancesExcluded'))
    if (scope.excludesWorktop) scope.notes.push(note('estimate.scope.worktopExcluded'))
    if (scope.excludesStone) scope.notes.push(note('estimate.scope.stoneExcluded'))
    if (scope.includesDelivery) scope.notes.push(note('estimate.scope.deliveryIncluded'))
    if (scope.includesInstallation) scope.notes.push(note('estimate.scope.installationIncluded'))
    return scope
  }

  /** A size beyond what the pack calls usual stays as it was typed; the hint says so. */
  const flagUnusual = (component: Component): Component => {
    const caps = words.sizeCaps
    const cap =
      component.componentClass === 'kitchen_run' ? caps.run
      : component.componentClass === 'tall_cabinet_block' ? caps.tall
      : component.componentClass === 'island' ? (component.unit === 'm2' ? caps.islandArea : caps.island)
      : component.componentClass === 'worktop_surface' ? caps.worktop
      : component.componentClass === 'base_unit' && component.unit === 'piece' && component.widthM !== undefined ? caps.singleUnit
      : undefined
    if (cap === undefined) return component
    const measured = component.componentClass === 'base_unit' ? component.widthM ?? 0 : component.quantity
    if (!(measured > cap && measured > 0)) return component
    return { ...component, scopeNotes: [...component.scopeNotes, note('estimate.note.sizeUnusual', measure(measured), component.unit, measure(cap))] }
  }

  return {
    isKitchen: (text: string) => mentions(text.toLowerCase(), words.kitchenWords),
    parse(text: string): Input {
      const lower = text.toLowerCase()
      const materials = lex.materials(lower)
      const scope = parseScope(lower)
      let components: Component[] = []
      const drawerCount = parseDrawerCount(lower)
      const run = parseRun(lower)
      const baseWidth = run === undefined ? parseBaseUnitWidth(lower) : undefined

      if (run !== undefined) components.push(makeComponent({ type: 'base_cabinet_run', quantity: run, unit: 'lfm', drawerCount, materials, componentClass: 'kitchen_run' }))
      else if (baseWidth !== undefined) components.push(makeComponent({ type: 'base_cabinet_run', quantity: 1, unit: 'piece', widthM: baseWidth, drawerCount, materials, componentClass: 'base_unit' }))
      else if (mentions(lower, words.runGuessWords)) components.push(makeComponent({ type: 'base_cabinet_run', quantity: words.runGuessM, unit: 'lfm', drawerCount, materials, scopeNotes: [note('estimate.note.runMissing')], sizeQuality: 'estimated', componentClass: 'kitchen_run' }))

      if (mentions(lower, words.aggregateWords)) components.push(makeComponent({ type: 'aggregate_kitchen', quantity: 1, unit: 'scope', materials, componentClass: 'aggregate_kitchen' }))

      if (mentions(lower, words.islandWords)) {
        const marker = words.islandWords.find((word) => lower.includes(word)) ?? ''
        const dimensions = parseDimension(marker, lower) ?? parseDimension('', lower)
        const quantity = dimensions?.width ?? 1
        const footprint = (dimensions?.width ?? 0) * (dimensions?.height ?? 0)
        components.push(makeComponent({ type: 'island', quantity: footprint > 0 ? footprint : quantity, unit: footprint > 0 ? 'm2' : 'lfm', widthM: dimensions?.width, heightM: dimensions?.height, depthM: dimensions?.depth, materials, componentClass: 'island' }))
      }

      const standaloneTall = mentions(lower, words.tallStandaloneWords)
      const genericTall = mentions(lower, words.tallWords)
      const hasRun = components.some((c) => c.componentClass === 'kitchen_run')
      const hasIsland = components.some((c) => c.componentClass === 'island')
      const dimensions = hasIsland ? undefined : parseDimension('', lower)
      if (standaloneTall || (genericTall && (!hasRun || dimensions !== undefined))) {
        const width = dimensions?.width
        components.push(makeComponent({
          type: 'tall_cabinet_block', quantity: width ?? 1, unit: 'lfm', widthM: width, heightM: dimensions?.height, depthM: dimensions?.depth, materials,
          scopeNotes: width === undefined ? [note('estimate.note.tallWidthMissing')] : [], sizeQuality: width === undefined ? 'estimated' : 'measured', componentClass: 'tall_cabinet_block',
        }))
      }

      if (mentions(lower, words.wallWords)) components.push(makeComponent({ type: 'wall_cabinets', quantity: parseRun(lower) ?? 1, unit: 'lfm', materials }))

      if ((mentions(lower, words.worktopWords) || lex.mentionsWorktopSurface(lower)) && !scope.excludesWorktop && !scope.excludesStone) {
        const area = parseArea(lower) ?? 1
        components.push(makeComponent({ type: 'stone_countertop', quantity: area, unit: area === 1 ? 'scope' : 'm2', materials, componentClass: 'worktop_surface' }))
      }
      if (mentions(lower, words.deliveryWords) && !components.some((c) => c.type === 'delivery')) components.push(makeComponent({ type: 'delivery', quantity: 1, unit: 'scope' }))
      if (mentions(lower, words.installationWords) && !components.some((c) => c.type === 'installation')) components.push(makeComponent({ type: 'installation', quantity: 1, unit: 'scope' }))

      if (!components.length) {
        components.push(makeComponent({ type: 'other', quantity: 1, unit: 'scope', materials }))
        scope.notes.push(note('estimate.scope.unmapped'))
      }
      components = components.map(flagUnusual)
      return { rawText: text, components, materials, scope }
    },
  }
}
