// The estimator's pack as Resources/estimate_pack.json holds it: the kitchen model, the prices, the factors, the words. The code reads it and decides nothing from it by name.
// A pack that is missing a part reads as empty; the estimator then works with what is there and says what it lacks.

export type Front = { id: string; label: string; multiplier: number; thin: boolean; solidDrawers: boolean; signals: string[] }
export type Stage = { label: string; ratePerHour: number; minutesPerCabinet: number }
export type FrontMaterial = { label: string; perM2: number; materials: string[] }
export type LexiconEntry = { canonical: string; category: string; emit?: string; surfaces: string[] }
export type Cost = {
  stages: Stage[]; cabinetWidthM: number; islandFactor: number; laborShare: number; cabinetSurfaceM2: number; baseFrontHeightM: number; tallHeightM: number
  islandMinWidthM: number; islandFrontHeightM: number; islandFrontSides: number; boardPerM2: number; frontMaterials: FrontMaterial[]
}
export type Pricing = {
  addonMaterials: string[]; addonWords: string[]; addonAnchorWords: string[]; addonRejectWords: string[]; singleUnitWords: string[]; largeUnitWords: string[]
  ruleAnchorPrefix: string; alternativeWords: string[]; singleUnitAtomMax?: number; singleUnitMin: number; logisticsMax?: number
  materials: { material: string; missingFactor: number; bonus: number; addonBonus?: number }[]
  runWords: { word: string; bonus: number }[]
  areaFactors: { materials: string[]; factor: number }[]
  ruleAnchors: { id: string; material: string; byArea: boolean }[]
  weights: { atom: number; rule: number; material: number; addon: number; singleUnit: number; densitySame: number; densityNear: number; alternative: number; ruleWeight: number; minWeight: number; minScale: number }
  spread: { unmeasured: number; floorSingleUnit: number; floor: number; max: number; singleUnit: number; manyFrom: number; many: number; fewFrom: number; few: number; one: number }
  densityBands: number[]; anchorClasses: { componentClass: string; words: string[] }[]; sumWords: string[]; frontMaterials: string[]
}
export type SeedAnchor = { id: string; component: string; price: number; title: string; quote: string; componentClass: string }
export type Request = {
  kitchenWords: string[]; runUnits: string[]; lengthUnits: string[]; runWords: string[]; runSuffixes: string[]; runGuessWords: string[]; runGuessM: number
  singleUnitWords: string[]; singleUnitShort: string; aggregateWords: string[]; islandWords: string[]; tallStandaloneWords: string[]; tallWords: string[]
  wallWords: string[]; worktopWords: string[]; deliveryWords: string[]; installationWords: string[]; withoutDelivery: string[]; withoutInstallation: string[]
  withoutAppliances: string[]; withoutWorktop: string[]; withoutStone: string[]; areaUnits: string[]; drawerWords: string[]; numberWords: Record<string, number>
  /** Sizes a pack considers unusual: the estimate still takes what was typed and shows a hint. */
  sizeCaps: { run?: number; tall?: number; island?: number; islandArea?: number; worktop?: number; singleUnit?: number }
}
/** How the company's tables read for this pack: the columns of the table of values, of the table of anchors and of the table of incoming offers. */
export type Source = {
  parameters: { key: string; value: string }
  anchors: Record<string, string>
  offers: { columns: Record<string, string>; incomingWords: string[] }
}
export type Pack = {
  name: string
  lexicon: { rewrites: { from: string; to: string }[]; worktopCategories: string[]; entries: LexiconEntry[] }
  cost: Cost
  fronts: Front[]
  solidDrawerMaterials: string[]
  /** The kitchen model's numbers (keys as the company's table names them: fixkosten_sockel, variabel_pro_korpus ...). */
  cabinet: Record<string, number>
  pricing: Pricing
  request: Request
  seed: { project: string; trade: string; confidence: number; reason: string; notes: string; anchors: SeedAnchor[] }
  source: Source
}

const none = [] as string[]
export const emptyPack: Pack = {
  name: '',
  lexicon: { rewrites: [], worktopCategories: [], entries: [] },
  cost: { stages: [], cabinetWidthM: 0, islandFactor: 1, laborShare: 0, cabinetSurfaceM2: 0, baseFrontHeightM: 0, tallHeightM: 0, islandMinWidthM: 0, islandFrontHeightM: 0, islandFrontSides: 0, boardPerM2: 0, frontMaterials: [] },
  fronts: [],
  solidDrawerMaterials: none,
  cabinet: {},
  pricing: {
    addonMaterials: none, addonWords: none, addonAnchorWords: none, addonRejectWords: none, singleUnitWords: none, largeUnitWords: none, ruleAnchorPrefix: '', alternativeWords: none,
    singleUnitMin: 0, materials: [], runWords: [], areaFactors: [], ruleAnchors: [],
    weights: { atom: 0, rule: 0, material: 0, addon: 0, singleUnit: 0, densitySame: 0, densityNear: 0, alternative: 0, ruleWeight: 0, minWeight: 0.1, minScale: 0 },
    spread: { unmeasured: 0, floorSingleUnit: 0, floor: 0, max: 1, singleUnit: 0, manyFrom: 0, many: 0, fewFrom: 0, few: 0, one: 0 },
    densityBands: [], anchorClasses: [], sumWords: none, frontMaterials: none,
  },
  request: {
    kitchenWords: none, runUnits: none, lengthUnits: none, runWords: none, runSuffixes: none, runGuessWords: none, runGuessM: 0, singleUnitWords: none, singleUnitShort: '',
    aggregateWords: none, islandWords: none, tallStandaloneWords: none, tallWords: none, wallWords: none, worktopWords: none, deliveryWords: none, installationWords: none,
    withoutDelivery: none, withoutInstallation: none, withoutAppliances: none, withoutWorktop: none, withoutStone: none, areaUnits: none, drawerWords: none, numberWords: {}, sizeCaps: {},
  },
  seed: { project: '', trade: '', confidence: 0, reason: '', notes: '', anchors: [] },
  source: { parameters: { key: '', value: '' }, anchors: {}, offers: { columns: {}, incomingWords: [] } },
}

const merge = <T>(base: T, over: unknown): T => {
  if (Array.isArray(base) || typeof base !== 'object' || base === null) return (over === undefined || over === null ? base : over) as T
  const out: Record<string, unknown> = { ...(base as Record<string, unknown>) }
  if (over && typeof over === 'object' && !Array.isArray(over)) for (const [key, value] of Object.entries(over)) out[key] = key in out ? merge(out[key], value) : value
  return out as T
}

/** The pack as the file holds it, over the empty one, so a part the file lacks reads as empty. */
export const readPack = (raw: unknown): Pack => merge(emptyPack, raw)
