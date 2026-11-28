// Port of DrawingSetupStore.packs, SetupLayerEngine.apply and Packs.decodeCI/decodeTemplate (fields the front view needs).
import type { KitchenSetup } from './model'
import raw from '@resources/draws_setup.json'

const levels = ['default', 'company', 'workshop', 'user', 'project']

function put(value: unknown, keys: string[], object: Record<string, any>): Record<string, any> {
  const [first, ...rest] = keys
  if (first === undefined) return object
  const copy = { ...object }
  copy[first] = rest.length === 0 ? value : put(value, rest, (object[first] as Record<string, any>) ?? {})
  return copy
}

function applyLayers(layers: any[], kitchen: Record<string, any>): Record<string, any> {
  const ordered = layers
    .map((layer, index) => ({ layer, index, rank: levels.indexOf(layer?.level) }))
    .filter((e) => e.rank >= 0)
    .sort((a, b) => a.rank - b.rank || a.index - b.index)
  let out = kitchen
  for (const { layer } of ordered) {
    const entries = layer.values
    if (!entries || typeof entries !== 'object') continue
    for (const path of Object.keys(entries).sort()) {
      const entry = entries[path]
      if (!entry || !['decided', 'proposed', 'open'].includes(entry.status)) continue
      if (entry.value !== undefined && entry.value !== null) out = put(entry.value, path.split('.'), out)
    }
  }
  return out
}

export interface CIPack {
  ink: string; paper: string; lineEdge: number; lineDimension: number; lineExtension: number; lineTick: number
  textDimension: number; textTitle: number; weightTitle: number; tints: Record<string, string>; colorDimension: string
}

export interface TemplatePack {
  band: number; chainOffset: number; chainStep: number; minPaperLength: number; tick: number; extensionGap: number
  titleOffset: number; scales: number[]; viewTitles: Record<string, string>
  dim?: { stub: number; overrun: number; tick: number; text: number }
}

export interface SheetTemplate { name?: string; format?: string; width: number; height: number; margin: number; column: number; gap: number }

export interface Packs {
  kitchen: KitchenSetup
  ci: CIPack
  template: TemplatePack
  sheet: SheetTemplate
  widthChain: string[]
  heightChain: string[]
  frontCell: { width: number; height: number }
}

export function loadPacks(): Packs {
  const setup = raw as any
  const drawing = setup.drawing
  const own = drawing.kitchen as Record<string, any>
  const applied = applyLayers(own.layers ?? [], own)
  const k = applied
  const kitchen: KitchenSetup = {
    ...(k as any),
    heights: { plinth: k.heights.plinth, cabinet: k.heights.carcass, worktop: k.heights.worktop },
  }
  const c = drawing.ci
  const ci: CIPack = {
    ink: c.ink, paper: c.paper, lineEdge: c.lineEdge, lineDimension: c.lineDimension, lineExtension: c.lineExtension,
    lineTick: c.lineTick, textDimension: c.textDimension, textTitle: c.textTitle, weightTitle: c.weightTitle,
    tints: c.tints ?? {}, colorDimension: c.colorDimension ?? c.ink,
  }
  const t = drawing.template
  const template: TemplatePack = {
    band: t.band, chainOffset: t.chainOffset, chainStep: t.chainStep, minPaperLength: t.minPaperLength, tick: t.tick,
    extensionGap: t.extensionGap, titleOffset: t.titleOffset, scales: t.scales, viewTitles: t.viewTitles, dim: t.dim ?? undefined,
  }
  const layout = drawing.layouts[0]
  const front = layout.cells.find((cell: any) => cell.view !== 'iso' && cell.view !== 'perspective')
  return {
    kitchen, ci, template, sheet: setup.sheet,
    widthChain: drawing.chain?.width ?? [], heightChain: drawing.chain?.height ?? [],
    frontCell: { width: front.width, height: front.height },
  }
}
