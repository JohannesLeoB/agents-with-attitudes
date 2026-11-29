// Port of PlanSheet, SheetPaper, TitleBlock, PlanEngine.inventory/facts and DrawsText.lists/cells: one A3 sheet as items in mm.
import tokens from '@resources/tokens.json'
import { locale, t, tn } from '../../core/texts'
import { board, extent, isoElevation, type Cell, type SheetItem, type ViewSpec } from './composer'
import { generate, make, type Problem } from './kitchen'
import { flawsOf, markFlaws, type Flaw } from './problems'
import { DrawsError, type Front, type Part, type Variant, type Zone } from './model'
import { cabinetFor, cabinetParts, kitchenSpec, lookOf, parseSegments } from './plan'
import type { IsoStyle, Packs } from './setup'

/** The part of tokens.json read here: the light paper colours (each `$value.hex`) and the plan stamp tracking ratio. */
const readable = tokens as unknown as {
  color: { light: Record<string, { $value: { hex: string } }> }
  ratio: { planStampTracking: { $value: number } }
}
const light = readable.color.light
const paperColor = (name: string): string => light[name].$value.hex
const ink = paperColor('sheetInk'), inkTertiary = paperColor('sheetInkTertiary'), signal = paperColor('signal')
/** The colour that marks a cabinet with a problem on the paper. */
export const flawColor = signal
const pointsPerMillimetre = 72 / 25.4
const stampTracking = readable.ratio.planStampTracking.$value

/** SheetDrawing.defaults: the look from the setup, the CI's iso shades, faces and accent from the light paper colours. */
export function defaultStyle(packs: Packs, look: { azimuth: number; tilt: number }): { view: ViewSpec; iso: IsoStyle } {
  return {
    view: { kind: 'iso', azimuth: look.azimuth ?? 45, elevation: look.tilt ?? isoElevation },
    iso: { ...packs.ci.iso, faces: [paperColor('sheetWell'), paperColor('sheetLineStrong'), paperColor('sheetLine')], accentColor: paperColor('signal') },
  }
}

export interface PlanResult { items: SheetItem[]; problems: string[]; flaws: Flaw[]; scale?: number }

const drawn = (zone: Zone) => parseSegments(zone.segments).length > 0

/** The rows of the plan: a zone drawn on its own, or several zones joined round corners into one kitchen. */
export function rowsOf(variant: Variant): number[][] {
  const rows: number[][] = []
  variant.zones.forEach((zone, index) => {
    if (!drawn(zone)) return
    if (zone.join && rows.length) rows[rows.length - 1].push(index)
    else rows.push([index])
  })
  return rows
}

type Library = Parameters<typeof kitchenSpec>[1]

/** One row as a kitchen; a joined zone is a second run that starts at the corner of the one before it. */
export function rowKitchen(row: number[], packs: Packs, library: Library, variant: Variant): { parts: Part[]; problems: Problem[] } | undefined {
  const specs = row.map((index) => kitchenSpec(variant.zones[index], library, packs.kitchen, 'z' + row[0], variant.heights, lookOf(variant)))
  const first = specs[0]
  if (!first) return undefined
  const joined = specs.slice(1).flatMap((spec) => (spec ? spec.runs.map((run) => ({ ...run, origin: undefined, turn: undefined })) : []))
  return generate({ ...first, runs: [...first.runs, ...joined] }, packs.kitchen)
}

function planScale(variant: Variant, packs: Packs, library: Library): number | undefined {
  const rows = rowsOf(variant)
  const size = rowSize(packs, rows.length)
  const extents = rows.flatMap((row) => {
    try { const made = rowKitchen(row, packs, library, variant); return made?.parts.length ? [made.parts] : [] } catch { return [] }
  })
  return extents.length ? drawingScale(extents, packs, size) : undefined
}

export function planSheet(variant: Variant, packs: Packs, library: Library, options: {
  layout?: string; scale?: number; style: { view: ViewSpec; iso: IsoStyle }; dimensions: boolean; date: Date; facts?: Record<string, string>
}): PlanResult {
  const s = packs.sheet
  const items: SheetItem[] = []
  const problems: string[] = []
  const flaws: Flaw[] = []
  const pt = (size: number) => size / pointsPerMillimetre
  // SheetPaper: white sheet, frame inset by the margin, stroke inside.
  items.push({ t: 'rect', x: 0, y: 0, w: s.width, h: s.height, fill: packs.ci.paper })
  items.push({ t: 'rect', x: s.margin + s.thick / 2, y: s.margin + s.thick / 2, w: s.width - 2 * s.margin - s.thick, h: s.height - 2 * s.margin - s.thick,
    stroke: ink, width: s.thick })
  const drawingWidth = s.width - s.margin * 2 - s.column
  const columnX = s.margin + drawingWidth
  items.push({ t: 'rect', x: columnX, y: s.margin, w: s.thin, h: s.height - s.margin * 2, fill: ink })

  const rows = rowsOf(variant)
  const scale = options.scale && options.scale > 0 ? options.scale : planScale(variant, packs, library)
  const layout = packs.layouts.find((l) => l.id === options.layout) ?? packs.layouts[0]
  if (rows.length && scale) {
    const size = rowSize(packs, rows.length)
    rows.forEach((row, at) => {
      const index = row[0]
      const zone = variant.zones[index]
      const top = s.margin + s.gap + at * (2 * s.gap + size.height)
      const name = zone.name || t('draws.zone.default', index + 1)
      items.push({ t: 'text', text: name, x: s.margin + s.gap, y: top, size: pt(s.titleSize), anchor: 'start', weight: 500, color: ink, rotation: 0, baseline: 'top' })
      try {
        const made = rowKitchen(row, packs, library, variant)
        const parts = made?.parts
        if (!made || !parts?.length) return
        const ox = s.margin + s.gap, oy = top + s.gap
        const cells: Cell[] = layout.cells.map((cell) => {
          const flat = cell.view !== 'iso' && cell.view !== 'perspective'
          return { view: cell.view, x: ox + cell.x * size.width, y: oy + cell.y * size.height, w: cell.width * size.width, h: cell.height * size.height,
            scale: flat ? scale : undefined, dims: flat && options.dimensions }
        })
        const view = { ...options.style.view, distance: packs.perspective * Math.max(0, ...parts.map((p) => Math.max(p.w, p.d, p.h))) }
        const drawing = board(parts, packs, cells, view, options.style.iso).items
        items.push(...drawing)
        // A cabinet that has a problem stays in the drawing and gets a frame and a sentence that names it.
        const own = row.flatMap((member, run) => flawsOf(made.problems.filter((p) => p.run === run), variant.zones[member], member, packs, library))
        const flat = cells.find((cell) => cell.scale !== undefined)
        items.push(...markFlaws(drawing, own, 'z' + index, signal, s.thick, flat))
        own.forEach((flaw, line) => items.push({ t: 'text', text: flaw.text, x: s.margin + s.gap, y: top + pt(s.titleSize) * 1.3 + line * pt(s.labelSize) * 1.3, size: pt(s.labelSize), anchor: 'start',
          weight: 400, color: signal, rotation: 0, baseline: 'top' }))
        flaws.push(...own)
        problems.push(...own.map((flaw) => flaw.text))
      } catch (error) {
        const reason = t('draws.plan.drawingFailed', (error as Error).message)
        problems.push(`${name}: ${reason}`)
        items.push({ t: 'text', text: reason, x: s.margin + s.gap, y: top + s.gap, size: pt(s.textSize), anchor: 'start', weight: 400, color: inkTertiary, rotation: 0, baseline: 'top' })
      }
    })
  } else {
    items.push({ t: 'text', text: t('draws.plan.noZone'), x: s.margin + s.gap, y: s.margin + s.gap, size: pt(s.textSize), anchor: 'start', weight: 400,
      color: inkTertiary, rotation: 0, baseline: 'top' })
  }
  column(items, variant, packs, library, scale, options.date, options.facts ?? {}, columnX + s.thin)
  return { items, problems, flaws, scale }
}

/** The sheet at a paper size: the template's margins, column and gaps scale with the paper, text with its square root. Without a known format the template as it is. */
export function sheetAt(packs: Packs, format: string): Packs['sheet'] {
  const base = packs.sheet
  const chosen = base.formats?.find((f) => f.id === (format || base.defaultFormat))
  if (!chosen) return base
  const f = Math.min(chosen.width / base.width, chosen.height / base.height)
  const g = Math.sqrt(f)
  return {
    ...base, format: chosen.name, width: chosen.width, height: chosen.height,
    margin: base.margin * f, column: base.column * f, gap: base.gap * f, logoHeight: base.logoHeight * f,
    labelSize: base.labelSize * g, textSize: base.textSize * g, titleSize: base.titleSize * g, stampSize: base.stampSize * g,
  }
}

// MARK: Column: lists at the top, title block and stamp at the foot

function column(items: SheetItem[], variant: Variant, packs: Packs, library: Parameters<typeof kitchenSpec>[1], scale: number | undefined,
  date: Date, project: Record<string, string>, x: number) {
  const s = packs.sheet
  const pt = (size: number) => size / pointsPerMillimetre
  const width = s.column - s.thin
  const left = x + s.gap, right = x + width - s.gap
  let y = s.margin + s.gap + s.logoHeight + s.gap
  for (const list of lists(variant, packs, library)) {
    if (!list.lines.length) continue
    items.push({ t: 'text', text: list.title.toLocaleUpperCase(locale), x: left, y, size: pt(s.labelSize), anchor: 'start', weight: 500, color: inkTertiary,
      rotation: 0, baseline: 'top' })
    y += pt(s.labelSize) * 1.2 + s.gap / 2
    for (const line of list.lines) {
      items.push({ t: 'text', text: line, x: left, y, size: pt(s.textSize), anchor: 'start', weight: 400, color: ink, rotation: 0, baseline: 'top' })
      y += pt(s.textSize) * 1.2 + s.gap / 2
    }
    y += s.gap / 2
  }
  // TitleBlock: pairs of narrow cells share a row, wide cells take one.
  const facts = factsFor(project, variant, scale, s.format ?? '', date, s.dateFormat)
  const cells = s.fields.map((field) => ({ label: field.label, value: field.text ? field.text : facts[(field.source ?? '').toLowerCase()] ?? '', wide: !!field.wide }))
  const rows: typeof cells[] = []
  for (const cell of cells) {
    const last = rows[rows.length - 1]
    if (!cell.wide && last && last.length === 1 && !last[0].wide) last.push(cell)
    else rows.push([cell])
  }
  const pad = s.gap / 2
  const label = pt(s.labelSize) * 1.2, value = pt(s.textSize) * 1.2
  const rowHeight = pad + label + pad / 2 + value + pad
  const stamp = t('draws.stage.' + variant.stage).toLocaleUpperCase(locale)
  const stampHeight = stamp ? pad * 2 + pt(s.stampSize) * 1.2 : 0
  const total = rows.length * rowHeight - (rows.length - 1) * s.thin + (stamp ? stampHeight - s.thin : 0)
  let top = s.height - s.margin - s.gap - total
  const boxWidth = right - left
  for (const row of rows) {
    const cellWidth = (boxWidth + (row.length - 1) * s.thin) / row.length
    row.forEach((cell, i) => {
      const cx = left + i * (cellWidth - s.thin)
      items.push({ t: 'rect', x: cx + s.thin / 2, y: top + s.thin / 2, w: cellWidth - s.thin, h: rowHeight - s.thin, stroke: ink, width: s.thin })
      items.push({ t: 'text', text: cell.label, x: cx + pad, y: top + pad, size: pt(s.labelSize), anchor: 'start', weight: 400, color: inkTertiary, rotation: 0, baseline: 'top' })
      items.push({ t: 'text', text: cell.value, x: cx + pad, y: top + pad + label + pad / 2, size: pt(s.textSize), anchor: 'start', weight: 500, color: ink,
        rotation: 0, baseline: 'top' })
    })
    top += rowHeight - s.thin
  }
  if (stamp) {
    items.push({ t: 'rect', x: left + s.thin / 2, y: top + s.thin / 2, w: boxWidth - s.thin, h: stampHeight - s.thin, stroke: ink, width: s.thin })
    items.push({ t: 'text', text: stamp, x: left + boxWidth / 2, y: top + pad, size: pt(s.stampSize), anchor: 'middle', weight: 600, color: ink, rotation: 0,
      baseline: 'top', tracking: pt(s.stampSize) * stampTracking })
  }
}

function factsFor(project: Record<string, string>, variant: Variant, scale: number | undefined, format: string, date: Date, dateFormat: string) {
  const facts: Record<string, string> = {}
  for (const [key, value] of Object.entries(project)) facts[key.toLowerCase()] = value
  const known: Record<string, string> = {
    revision: variant.plan.revision, zeichner: variant.plan.drafter, datum: formatDate(date, dateFormat), massstab: scale ? `1:${scale}` : '', format, stufe: t('draws.stage.' + variant.stage), variante: variant.letter,
  }
  for (const [key, value] of Object.entries(known)) if (value) facts[key] = value
  return facts
}

/** The subset of Unicode date patterns the sheets use: dd, d, MM, M, yyyy, yy, HH, mm. */
function formatDate(date: Date, format: string) {
  const two = (n: number) => String(n).padStart(2, '0')
  return format.replace(/yyyy|yy|dd|d|MM|M|HH|mm/g, (token) => {
    switch (token) {
      case 'yyyy': return String(date.getFullYear())
      case 'yy': return two(date.getFullYear() % 100)
      case 'dd': return two(date.getDate())
      case 'd': return String(date.getDate())
      case 'MM': return two(date.getMonth() + 1)
      case 'M': return String(date.getMonth() + 1)
      case 'HH': return two(date.getHours())
      default: return two(date.getMinutes())
    }
  })
}

// MARK: Inventory and lists

interface Inventory { cabinets: number; devices: Record<string, number>; drawers: number; open: number; shelves: number }

function tally(fronts: Front[], inv: Inventory) {
  for (const front of fronts) {
    switch (front.type) {
      case 'drawers': inv.drawers += front.count ?? 1; break
      case 'open': inv.open++; break
      case 'appliance': if (front.appliance) inv.devices[front.appliance] = (inv.devices[front.appliance] ?? 0) + 1
    }
  }
}

export function inventory(variant: Variant, packs: Packs, library: Parameters<typeof kitchenSpec>[1]): Inventory {
  const inv: Inventory = { cabinets: 0, devices: {}, drawers: 0, open: 0, shelves: 0 }
  for (const zone of variant.zones) {
    parseSegments(zone.segments).forEach((_, index) => {
      const made = cabinetFor(zone, index, library, packs.kitchen)
      // A shelf is a shelf in every list: the shelf parts the cabinet's construction has, the ones Korpus draws.
      // A carcass is a cabinet whose generated parts have sides; a cabinet an appliance fills completely has none. A sink cabinet is a carcass.
      try {
        const parts = cabinetParts(made, packs.kitchen, variant.heights)
        inv.shelves += parts.filter((p) => p.kind === 'shelf').length
        if (parts.some((p) => p.name === packs.kitchen.words['side'])) inv.cabinets++
      } catch (error) {
        if (!(error instanceof DrawsError)) throw error
        inv.cabinets++ /* too small to build is still a carcass; it has no shelves to count */
      }
      const fallback = make(packs.kitchen.kinds[made.kind]?.front ?? '', packs.kitchen)
      tally(made.fronts ?? (fallback ? [fallback] : []), inv)
    })
  }
  return inv
}

function lists(variant: Variant, packs: Packs, library: Parameters<typeof kitchenSpec>[1]) {
  const inv = inventory(variant, packs, library)
  const devices = Object.entries(inv.devices).filter(([, count]) => count > 0).map(([key, count]) => t('draws.plan.device', count, packs.kitchen.appliance[key]?.name ?? key))
  const accessories = [tn('draws.plan.cabinets', inv.cabinets), ...([['drawer', inv.drawers], ['open', inv.open], ['shelves', inv.shelves]] as const)
    .filter(([, count]) => count > 0).map(([key, count]) => t('draws.plan.accessory.' + key, count))]
  return [
    { title: t('draws.plan.devices'), lines: devices },
    { title: t('draws.plan.accessories'), lines: inv.cabinets > 0 ? accessories : [] },
  ]
}

// Port of PlanEngine.rowSize and drawingScale: one scale for every row's flat view, from the first layout's flat cell.
function rowSize(packs: Packs, rows: number) {
  const s = packs.sheet
  const count = Math.max(rows, 1)
  const drawingWidth = s.width - s.margin * 2 - s.column - s.gap * 2
  const drawingHeight = s.height - s.margin * 2 - s.gap * 2
  return { width: Math.max(drawingWidth, 0), height: Math.max((drawingHeight - s.gap * (count * 2 - 1)) / count, 0) }
}

function drawingScale(zones: Part[][], packs: Packs, size: { width: number; height: number }): number | undefined {
  const t = packs.template
  const front = packs.layouts[0]?.cells.find((cell) => cell.view !== 'iso' && cell.view !== 'perspective')
  if (!front) return undefined
  const extents = zones.map((parts) => extent(parts, front.view))
  const room = { width: size.width * front.width - 2 * t.band, height: size.height * front.height - 2 * t.band }
  const steps = t.scales.filter((s) => s > 0).sort((a, b) => a - b)
  return steps.find((step) => extents.every((e) => e.w / step <= room.width && e.h / step <= room.height)) ?? steps[steps.length - 1]
}
