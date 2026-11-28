// Port of PlanEngine.rowSize and drawingScale: one scale for every row's flat view, from the first layout's flat cell.
import { extent } from './composer'
import type { Part } from './model'
import type { Packs } from './setup'

export function rowSize(packs: Packs, rows: number) {
  const s = packs.sheet
  const count = Math.max(rows, 1)
  const drawingWidth = s.width - s.margin * 2 - s.column - s.gap * 2
  const drawingHeight = s.height - s.margin * 2 - s.gap * 2
  return { width: Math.max(drawingWidth, 0), height: Math.max((drawingHeight - s.gap * (count * 2 - 1)) / count, 0) }
}

export function drawingScale(zones: Part[][], packs: Packs, size: { width: number; height: number }): number | undefined {
  const t = packs.template
  const front = packs.layouts[0]?.cells.find((cell) => cell.view !== 'iso' && cell.view !== 'perspective')
  if (!front) return undefined
  const extents = zones.map((parts) => extent(parts, front.view))
  const room = { width: size.width * front.width - 2 * t.band, height: size.height * front.height - 2 * t.band }
  const steps = t.scales.filter((s) => s > 0).sort((a, b) => a - b)
  return steps.find((step) => extents.every((e) => e.w / step <= room.width && e.h / step <= room.height)) ?? steps[steps.length - 1]
}
