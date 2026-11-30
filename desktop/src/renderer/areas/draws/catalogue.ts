// What a pack brings to Draws besides the generator's own values: the cabinet types of its catalogue and the drawer runners.
// Both are data in Resources; the code knows no cabinet and no maker by name. Rules here only hint, they never refuse.
import archetypes from '@resources/draws_archetypes.json'
import catalogue from '@resources/draws_catalogue.json'
import runners from '@resources/draws_runners.json'
import { createStore } from '../../core/store'
import type { CabinetGroup, CabinetKind, Compartment, FrontType, LibraryCabinet } from './model'
import type { OwnType } from './plan'

// ======== catalogue ========

interface CatalogueType {
  id: string; de: string; en: string; kind: CabinetKind; group: CabinetGroup; width: number; height?: number
  fronts: { kind: FrontType; share: number }[]
  tags?: string[]
}

/** The catalogue's types in the language of the texts. */
export function catalogueTypes(language: 'de' | 'en') {
  return (catalogue as { types: CatalogueType[] }).types.map((type) => ({
    id: type.id, name: type[language] || type.de, kind: type.kind, group: type.group, width: type.width, height: type.height, fronts: type.fronts, tags: type.tags,
  }))
}
export type CatalogueEntry = ReturnType<typeof catalogueTypes>[number]

interface Runner { key: string; maker: string; series: string; model: string; lengths: number[]; allowance: number; system: string }
interface System { id: string; name: string; /** What the system is made of: `legrabox` (metal sides) or `wood`. */ material?: string; minFront?: number; runners?: string[] }

/** The drawer systems of the pack (Legrabox, Tandem, Movento, solid wood). */
export const drawerSystems = (runners as { systems: System[] }).systems

/** The least height of a front the system takes, where the pack knows it; `undefined` lets the pack's smallest drawer height stand. */
export const systemMinFront = (system: string | undefined) => drawerSystems.find((s) => s.id === system)?.minFront

/** The runner and nominal length that fit an inside depth: the longest length whose length plus allowance is within it. With a system only that system's runners count. `undefined` when none fits. */
export function runnerFor(insideDepth: number, system?: string): { name: string; length: number; needs: number } | undefined {
  let best: { name: string; length: number; needs: number } | undefined
  const chosen = drawerSystems.find((s) => s.id === system)
  const allowed = chosen ? chosen.runners ?? [chosen.id] : undefined
  for (const runner of (runners as { runners: Runner[] }).runners) {
    if (allowed && !allowed.includes(runner.system)) continue
    for (const length of runner.lengths) {
      if (length + runner.allowance <= insideDepth && (!best || length > best.length)) {
        best = { name: `${runner.maker} ${runner.series} ${runner.model}`, length, needs: length + runner.allowance }
      }
    }
  }
  return best
}

/** The cabinet types the user defined, one click each from a cabinet of a design. Kept in the app, listed in the library next to the catalogue. */
export const ownTypes = createStore('draws-own-types', { types: [] as OwnType[] })

// ======== Zone templates ========

// Zone templates of the pack (Resources/draws_archetypes.json): a zone's worth of cabinets, each a width and the Fächer it holds.

interface TemplateCabinet {
  width: number; kind?: string; type?: string; short?: string; height?: number; depth?: number; fits?: Compartment[]
}
interface Archetype { id: string; de: string; en: string; name: { de: string; en: string }; cabinets: TemplateCabinet[] }

export function templates(language: 'de' | 'en') {
  return (archetypes as { archetypes: Archetype[] }).archetypes.map((a) => ({ id: a.id, title: a[language] || a.de, zoneName: a.name[language] || a.name.de, count: a.cabinets.length, cabinets: a.cabinets }))
}
export type Template = ReturnType<typeof templates>[number]

/** The stored zone a template stands for. The shorthand after each width is the code of the cabinet's type in the library; everything else is typed values. */
export function templateZone(template: Template, library: LibraryCabinet[]) {
  const code = (c: TemplateCabinet) =>
    c.short ?? (c.type ? library.find((l) => l.id === 'catalogue/' + c.type)?.code : undefined) ?? (c.kind ? library.find((l) => l.id === 'pack/' + c.kind)?.code : undefined) ?? ''
  return {
    id: crypto.randomUUID().toUpperCase(),
    name: template.zoneName,
    segments: template.cabinets.map((c) => `${c.width}${code(c)}`).join(' '),
    compartments: template.cabinets.map((c) => c.fits ?? []),
    overrides: template.cabinets.map((c) => ({
      ...(c.height ? { height: c.height } : {}), ...(c.depth ? { depth: c.depth } : {}),
      origin: { width: 'typed', ...(c.height ? { height: 'typed' } : {}), ...(c.depth ? { depth: 'typed' } : {}) },
    })),
  }
}
