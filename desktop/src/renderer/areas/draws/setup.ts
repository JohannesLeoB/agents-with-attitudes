// Port of DrawingSetupStore.packs, SetupLayerEngine.apply and Packs.decodeCI/decodeTemplate.
import type { KitchenSetup } from './model'
import raw from '@resources/draws_setup.json'

const levels = ['default', 'company', 'workshop', 'user', 'project']

type Tree = Record<string, unknown>
type Layer = { level?: string; values?: Record<string, { status?: string; value?: unknown } | null> } | null

function put(value: unknown, keys: string[], object: Tree): Tree {
  const [first, ...rest] = keys
  if (first === undefined) return object
  const copy = { ...object }
  copy[first] = rest.length === 0 ? value : put(value, rest, (object[first] as Tree) ?? {})
  return copy
}

function applyLayers(layers: Layer[], kitchen: Tree): Tree {
  const ordered = layers
    .map((layer, index) => ({ layer, index, rank: levels.indexOf(layer?.level ?? '') }))
    .filter((e) => e.rank >= 0)
    .sort((a, b) => a.rank - b.rank || a.index - b.index)
  let out = kitchen
  for (const { layer } of ordered) {
    const entries = layer?.values
    if (!entries || typeof entries !== 'object') continue
    for (const path of Object.keys(entries).sort()) {
      const entry = entries[path]
      if (!entry || !['decided', 'proposed', 'open'].includes(entry.status ?? '')) continue
      if (entry.value !== undefined && entry.value !== null) out = put(entry.value, path.split('.'), out)
    }
  }
  return out
}

/** The status (decided, proposed, open) of every value of the kitchen layers, by its path; the later layer wins. A value without an entry has none. */
function statusOf(layers: Layer[]): Record<string, string> {
  const found: Record<string, string> = {}
  const ordered = layers
    .map((layer, index) => ({ layer, index, rank: levels.indexOf(layer?.level ?? '') }))
    .filter((e) => e.rank >= 0)
    .sort((a, b) => a.rank - b.rank || a.index - b.index)
  for (const { layer } of ordered) {
    for (const [path, entry] of Object.entries(layer?.values ?? {})) {
      if (entry && entry.value !== undefined && entry.value !== null && ['decided', 'proposed', 'open'].includes(entry.status ?? '')) found[path] = entry.status!
    }
  }
  return found
}

export interface CIPack {
  ink: string; paper: string; lineEdge: number; lineDimension: number; lineExtension: number; lineTick: number
  textDimension: number; textTitle: number; weightTitle: number; tints: Record<string, string>; colorDimension: string
  accent: string; iso: IsoStyle
}

/** CIPack.iso merged with the drawing style: shades per face, edge and outline widths, floor shadow, accent. */
export interface IsoStyle {
  top: number; side: number; front: number; edge: number; outline: number; shadow: number; spread: number
  faces?: string[]; accent?: string; accentColor?: string
}

export interface LayoutCell { view: 'front' | 'back' | 'top' | 'left' | 'right' | 'iso' | 'perspective'; x: number; y: number; width: number; height: number }
export interface Layout { id: string; cells: LayoutCell[] }

export interface TemplatePack {
  band: number; chainOffset: number; chainStep: number; minPaperLength: number; tick: number; extensionGap: number
  titleOffset: number; scales: number[]; isoScales: number[]; viewTitles: Record<string, string>; titles: Record<string, string>
  dim?: { stub: number; overrun: number; tick: number; text: number }
}

export interface TitleField { id: string; label: string; source?: string; text?: string; wide?: boolean }

export interface SheetTemplate {
  name?: string; format?: string; width: number; height: number; margin: number; column: number; gap: number
  logoHeight: number; thin: number; thick: number; labelSize: number; textSize: number; titleSize: number; stampSize: number
  dateFormat: string; logo: string; fields: TitleField[]
}

export interface Packs {
  kitchen: KitchenSetup
  /** How sure each kitchen value of the pack is, by path such as `kinds.base.height`. */
  status: Record<string, string>
  ci: CIPack
  template: TemplatePack
  sheet: SheetTemplate
  widthChain: string[]
  heightChain: string[]
  layouts: Layout[]
  perspective: number
}

/** The parts of Resources/draws_setup.json read here; the file is the source of the values, this only names them. */
type RawKitchen = { heights: { plinth: number; carcass: number; worktop: number } }
type RawSetup = {
  drawing: {
    kitchen: Tree & { layers?: unknown[] }
    ci: Omit<CIPack, 'iso' | 'tints' | 'colorDimension' | 'accent'> & { tints?: Record<string, string>; colorDimension?: string; accent?: string; iso?: Partial<IsoStyle> }
    template: Omit<TemplatePack, 'isoScales' | 'titles'> & { isoScales?: number[]; titles?: Record<string, string> }
    chain?: { width?: string[]; height?: string[] }
    layouts: Layout[]
    perspective?: number
  }
  sheet: SheetTemplate
}

export function loadPacks(): Packs {
  const setup = raw as unknown as RawSetup
  const drawing = setup.drawing
  const own = drawing.kitchen
  const k = applyLayers((own.layers ?? []) as Layer[], own) as unknown as RawKitchen
  const kitchen: KitchenSetup = {
    ...(k as unknown as KitchenSetup),
    heights: { plinth: k.heights.plinth, cabinet: k.heights.carcass, worktop: k.heights.worktop },
  }
  const c = drawing.ci
  const ci: CIPack = {
    ink: c.ink, paper: c.paper, lineEdge: c.lineEdge, lineDimension: c.lineDimension, lineExtension: c.lineExtension,
    lineTick: c.lineTick, textDimension: c.textDimension, textTitle: c.textTitle, weightTitle: c.weightTitle,
    tints: c.tints ?? {}, colorDimension: c.colorDimension ?? c.ink, accent: c.accent ?? c.ink,
    iso: { top: 1, side: 1, front: 1, edge: c.lineEdge, outline: 0, shadow: 0, spread: 0, ...(c.iso ?? {}) },
  }
  const t = drawing.template
  const template: TemplatePack = {
    band: t.band, chainOffset: t.chainOffset, chainStep: t.chainStep, minPaperLength: t.minPaperLength, tick: t.tick,
    extensionGap: t.extensionGap, titleOffset: t.titleOffset, scales: t.scales, isoScales: t.isoScales ?? t.scales, viewTitles: t.viewTitles,
    titles: t.titles ?? {}, dim: t.dim ?? undefined,
  }
  return {
    kitchen, status: statusOf((own.layers ?? []) as Layer[]), ci, template, sheet: setup.sheet,
    widthChain: drawing.chain?.width ?? [], heightChain: drawing.chain?.height ?? [],
    layouts: drawing.layouts, perspective: drawing.perspective ?? 0,
  }
}
