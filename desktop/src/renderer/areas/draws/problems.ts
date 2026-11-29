// What is wrong with a cabinet, said in a sentence that names the cabinet, and the mark that shows it in the drawing.
// The kitchen stays drawn; a problem is a hint, never a refusal.
import { t } from '../../core/texts'
import type { SheetItem } from './composer'
import type { Problem } from './kitchen'
import type { LibraryCabinet, Zone } from './model'
import { cabinetFor, cabinetTitle, parseSegments } from './plan'
import type { Packs } from './setup'

/** One cabinet that needs a look: where it is and what to read. */
export interface Flaw { zone: number; segment: number; /** The run of a joined kitchen the cabinet stands in. */ run?: number; title: string; text: string; /** A hint of the pack: it is listed, not marked in the drawing. */ hint?: boolean }

export function flawsOf(problems: Problem[], zone: Zone, zoneIndex: number, packs: Packs, library: LibraryCabinet[]): Flaw[] {
  const segments = parseSegments(zone.segments)
  const row = zone.name || t('draws.zone.default', zoneIndex + 1)
  return problems.flatMap((problem): Flaw[] => {
    const segment = segments[problem.index]
    if (!segment) return []
    const name = cabinetTitle(cabinetFor(zone, problem.index, library, packs.kitchen), packs.kitchen)
    const detail = problem.code === 'size' ? t('draws.field.' + problem.args[0]) : problem.args[0] ?? ''
    const text = t('draws.problem.where', name, problem.index + 1, segment.width, row) + ' ' + t('draws.problem.' + problem.code, detail)
    return [{ zone: zoneIndex, segment: problem.index, run: problem.run, title: t('draws.problem.title', name, problem.index + 1), text }]
  })
}

/** The cabinets of a drawing that carry a flaw, drawn with a frame in the signal colour. `within` keeps to one view of a sheet. */
export function markFlaws(items: SheetItem[], flaws: Flaw[], prefix: string, color: string, width: number, within?: { x: number; y: number; w: number; h: number }): SheetItem[] {
  const marks: SheetItem[] = []
  const runs = new Map(flaws.filter((f) => f.run !== undefined).map((f) => [f.segment, f.run]))
  for (const segment of new Set(flaws.map((f) => f.segment))) {
    const own = new RegExp('^' + prefix + 'r' + (runs.get(segment) ?? '\\d+') + 'c' + segment + '(?![0-9])')
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
    for (const item of items) {
      if (item.t !== 'rect' || !item.id || !own.test(item.id)) continue
      if (within && (item.x + item.w / 2 < within.x || item.x + item.w / 2 > within.x + within.w || item.y + item.h / 2 < within.y || item.y + item.h / 2 > within.y + within.h)) continue
      x0 = Math.min(x0, item.x); y0 = Math.min(y0, item.y); x1 = Math.max(x1, item.x + item.w); y1 = Math.max(y1, item.y + item.h)
    }
    if (x1 > x0) marks.push({ t: 'rect', x: x0, y: y0, w: x1 - x0, h: y1 - y0, stroke: color, width })
  }
  return marks
}
