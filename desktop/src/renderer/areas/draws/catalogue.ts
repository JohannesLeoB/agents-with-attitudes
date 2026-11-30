// What a pack brings to Draws besides the generator's own values: the cabinet types of its catalogue and the drawer runners.
// Both are data in Resources; the code knows no cabinet and no maker by name. Rules here only hint, they never refuse.
import catalogue from '@resources/draws_catalogue.json'
import runners from '@resources/draws_runners.json'
import { createStore } from '../../core/store'
import type { CabinetGroup, CabinetKind, FrontType } from './model'
import type { OwnType } from './plan'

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
