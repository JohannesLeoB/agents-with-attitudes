// The pack's hints about a design (Resources/draws_rules.json). A hint names the cabinet it is about and never refuses anything.
// The rules know no cabinet by name: a cabinet "has" an appliance of the pack or a tag of its catalogue type.
import rules from '@resources/draws_rules.json'
import type { Flaw } from './problems'
import { t } from '../../core/texts'
import { make } from './kitchen'
import { cabinetFor, cabinetTitle, parseSegments } from './plan'
import type { LibraryCabinet, Variant } from './model'
import type { Packs } from './setup'

type Words = { de: string; en: string }
interface Rule {
  id: string; kind: 'beside' | 'near' | 'inside' | 'needs' | 'minWidth' | 'fitsRoom'
  has?: string; other?: string; mm?: number; title: Words; text: Words; textNone?: Words
}

const fill = (text: string, values: (string | number)[]) => values.reduce<string>((out, value, i) => out.replaceAll(`{${i + 1}}`, String(value)), text)

/** What each cabinet of a zone has: the appliances of its fronts and the tags of its type. */
function hasOf(variant: Variant, zone: number, packs: Packs, library: LibraryCabinet[]): Set<string>[] {
  const z = variant.zones[zone]
  return parseSegments(z.segments).map((_, index) => {
    const cab = cabinetFor(z, index, library, packs.kitchen)
    const fallback = make(packs.kitchen.kinds[cab.kind]?.front ?? '', packs.kitchen)
    const fronts = cab.fronts ?? (fallback ? [fallback] : [])
    return new Set([...fronts.flatMap((f) => (f.appliance ? [f.appliance] : [])), ...(cab.tags ?? [])])
  })
}

export function hintsOf(variant: Variant, packs: Packs, library: LibraryCabinet[], language: 'de' | 'en'): Flaw[] {
  const found: Flaw[] = []
  const hasAll = variant.zones.map((_, z) => hasOf(variant, z, packs, library))
  const room = variant.room
  for (const rule of (rules as { rules: Rule[] }).rules) {
    const title = rule.title[language]
    let shown = false
    const add = (zone: number, segment: number, text: string) => {
      const own = variant.zones[zone]
      const at = parseSegments(own.segments)[segment]
      const where = at && rule.kind !== 'fitsRoom'
        ? t('draws.problem.where', cabinetTitle(cabinetFor(own, segment, library, packs.kitchen), packs.kitchen), segment + 1, at.width, own.name || t('draws.zone.default', zone + 1)) + ' '
        : ''
      found.push({ zone, segment, title: rule.kind === 'fitsRoom' ? title : t('draws.problem.title', cabinetTitle(cabinetFor(own, segment, library, packs.kitchen), packs.kitchen), segment + 1), text: where + text, hint: true })
    }
    variant.zones.forEach((zone, z) => {
      const segments = parseSegments(zone.segments)
      const has = hasAll[z]
      if (rule.kind === 'fitsRoom') {
        const total = segments.reduce((sum, s) => sum + s.width, 0)
        const longest = Math.max(room.width ?? 0, room.depth ?? 0)
        if (longest > 0 && total > longest) add(z, 0, fill(rule.text[language], [zone.name || String(z + 1), total, longest]))
        return
      }
      segments.forEach((segment, i) => {
        if (!rule.has || !has[i].has(rule.has) || !rule.other) {
          if (rule.kind === 'minWidth' && rule.has && has[i].has(rule.has) && segment.width < (rule.mm ?? 0)) add(z, i, fill(rule.text[language], [segment.width]))
          return
        }
        const around = rule.kind === 'beside' ? [i - 1, i + 1] : rule.kind === 'near' ? [i - 1, i, i + 1] : rule.kind === 'inside' ? [i] : []
        if (rule.kind === 'needs') {
          if (!shown && !hasAll.some((zoneHas) => zoneHas.some((h) => h.has(rule.other!)))) { shown = true; add(z, i, rule.text[language]) }
          return
        }
        if (around.some((n) => has[n]?.has(rule.other!))) return
        const inRow = has.some((h) => h.has(rule.other!))
        add(z, i, !inRow && rule.textNone ? fill(rule.textNone[language], [zone.name || String(z + 1)]) : rule.text[language])
      })
    })
  }
  return found
}

export const hintName = (variant: Variant, flaw: Flaw, packs: Packs, library: LibraryCabinet[]) => {
  const zone = variant.zones[flaw.zone]
  return cabinetTitle(cabinetFor(zone, flaw.segment, library, packs.kitchen), packs.kitchen)
}
