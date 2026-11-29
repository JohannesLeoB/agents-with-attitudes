// Korpus: the construction view of the one cabinet picked in the open variant.
// Center draws its real parts (sides, bottom, top, back, shelves) in iso or front view; the lanes list the cabinets and hold the measures.
import { type ReactNode, useMemo } from 'react'
import { Chip, FieldRow, Fold, Hint, LaneRow, Placeholder, Stepper, Surface, ValueText } from '../../chrome'
import { t } from '../../core/texts'
import { board, extent, type SheetItem, type ViewSpec } from './composer'
import * as edit from './edits'
import { defaultShelves, generate, isOpening, shelfLimit, shelvesFor, SizeError } from './kitchen'
import { type CabinetMeasures, MeasureField, measuresOf, limits } from './measure'
import type { Cabinet, KindSetup, KitchenSpec, LibraryCabinet, Part, Variant } from './model'
import { cabinetFor, parseSegments, specHeights } from './plan'
import { atomOf, type IsoStyle, type Packs } from './setup'
import type { Editing } from './configure'
import type { Selection } from './work'

const scale = 10
const isoWorld = 140
const margin = 6

/** The cabinet picked in the open variant with everything the lanes need; drawing it is a separate step that may fail. */
export interface Picked {
  cabinet: Cabinet
  kind: KindSetup | undefined
  measures: CabinetMeasures | undefined
  title: string
  z: number
  i: number
}

/** What the cabinet is, by its own name, its appliance or its kind; never an id. */
export function titleOf(cabinet: Cabinet, packs: Packs): string {
  const device = cabinet.fronts?.find((f) => f.type === 'appliance' && f.appliance)?.appliance
  return cabinet.name ?? (device ? packs.kitchen.appliance[device]?.name : undefined) ?? packs.kitchen.kinds[cabinet.kind]?.name ?? ''
}

export function pickedOf(variant: Variant | undefined, selection: Selection, library: LibraryCabinet[], packs: Packs): Picked | undefined {
  const zone = variant?.zones[selection.zone]
  const segment = zone && parseSegments(zone.segments)[selection.segment]
  if (!variant || !zone || !segment) return undefined
  const cabinet = cabinetFor(zone, selection.segment, library, packs.kitchen)
  const override = zone.overrides[selection.segment] ?? {}
  return {
    cabinet, kind: packs.kitchen.kinds[cabinet.kind], title: titleOf(cabinet, packs), z: selection.zone, i: selection.segment,
    measures: measuresOf(cabinet, override, segment.width, packs.kitchen, variant.heights),
  }
}

/** The carcass parts of one cabinet alone: no fronts, worktop or neighbours; a cabinet that needs a host or hangs high is drawn on its own at the floor. */
export function carcassParts(variant: Variant, picked: Picked, packs: Packs): Part[] | { error: string } {
  try {
    const { cabinet, kind } = picked
    if (!kind) return { error: t('draws.carcass.unsupported') }
    const own: KindSetup = kind.mount === 'floor' ? kind : { ...kind, mount: 'wall' }
    const setup = own === kind ? packs.kitchen : { ...packs.kitchen, kinds: { ...packs.kitchen.kinds, [cabinet.kind]: own } }
    const spec: KitchenSpec = { runs: [{ origin: { x: 0, y: 0 }, turn: 0, items: [cabinet] }], worktop: false, plinth: true, wall: true, prefix: 'k', heights: specHeights(variant.heights) }
    const parts = generate(spec, setup, { construct: true }).parts
    if (!parts.length) return { error: t('draws.carcass.unsupported') }
    if (kind.mount === 'floor') return parts
    const low = Math.min(...parts.map((p) => p.z))
    return parts.map((p) => ({ ...p, z: p.z - low }))
  } catch (error) {
    return { error: error instanceof SizeError ? error.message : t('draws.carcass.unsupported') }
  }
}

interface Box { x: number; y: number; w: number; h: number }

function boundsOf(items: SheetItem[]): Box | undefined {
  const xs: number[] = [], ys: number[] = []
  for (const item of items) {
    switch (item.t) {
      case 'rect': xs.push(item.x, item.x + item.w); ys.push(item.y, item.y + item.h); break
      case 'line': xs.push(item.x1, item.x2); ys.push(item.y1, item.y2); break
      case 'polygon': item.points.forEach(([x, y]) => { xs.push(x); ys.push(y) }); break
      case 'text': {
        const width = item.text.length * item.size * 0.55
        const x0 = item.anchor === 'middle' ? item.x - width / 2 : item.anchor === 'end' ? item.x - width : item.x
        xs.push(x0, x0 + width); ys.push(item.y - item.size, item.y)
      }
    }
  }
  if (!xs.length) return undefined
  const x = Math.min(...xs), y = Math.min(...ys)
  return { x, y, w: Math.max(...xs) - x, h: Math.max(...ys) - y }
}

/** The drawing on its own paper card: the title moves above the drawing and the card is cut to fit. */
function onPaper(items: SheetItem[], packs: Packs): { items: SheetItem[]; world: Box } {
  const title = packs.ci.textTitle
  const heads = items.filter((i) => i.t === 'text' && i.size === title)
  const body = items.filter((i) => !heads.includes(i))
  const drawing = boundsOf(body) ?? { x: 0, y: 0, w: 1, h: 1 }
  const moved = heads.map((i) => ({ ...i, x: drawing.x, y: drawing.y - title * 0.8 }))
  const all = boundsOf([...body, ...moved]) ?? drawing
  const world = { x: all.x - margin, y: all.y - margin, w: all.w + 2 * margin, h: all.h + 2 * margin }
  return { items: [{ t: 'rect', ...world, fill: packs.ci.paper }, ...body, ...moved], world }
}

/** The carcass in iso or front view at the center, on paper. */
export function CarcassCanvas({ variant, packs, library, style, selection, mode, render }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; style: { view: ViewSpec; iso: IsoStyle }; selection: Selection
  mode: 'iso' | 'front'; render: (items: SheetItem[]) => ReactNode
}) {
  const picked = useMemo(() => pickedOf(variant, selection, library, packs), [variant, selection, library, packs])
  const picture = useMemo(() => {
    if (!variant || !picked) return undefined
    const parts = carcassParts(variant, picked, packs)
    if ('error' in parts) return parts
    const tpl = packs.template
    if (mode === 'iso') return onPaper(board(parts, packs, [{ view: 'iso', x: 0, y: 0, w: isoWorld, h: isoWorld, dims: false }], style.view, style.iso).items, packs)
    const e = extent(parts, 'front')
    const w = Math.max(e.w, 0) / scale + 2 * tpl.band + 2 * tpl.chainOffset + 2 * tpl.chainStep
    const h = (Math.max(e.h, 0) + Math.max(0, e.y)) / scale + 2 * tpl.band + 2 * tpl.chainOffset + 2 * tpl.chainStep
    return onPaper(board(parts, packs, [{ view: 'front', x: 0, y: 0, w, h, scale, dims: true }], style.view, style.iso).items, packs)
  }, [variant, picked, packs, style, mode])
  if (!picked || !picture) return <Placeholder text={t('draws.carcass.pick')} />
  if ('error' in picture) return <Hint>{picture.error}</Hint>
  return (
    <Surface world={picture.world} fitKey={`${variant?.id}-${mode}-${picture.world.w}-${picture.world.h}`}>
      {render(picture.items)}
    </Surface>
  )
}

/** Foot of the center lane: the measures as quiet chips, each with where it comes from. */
export function CarcassFoot({ variant, packs, library, selection }: { variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; selection: Selection }) {
  const picked = useMemo(() => pickedOf(variant, selection, library, packs), [variant, selection, library, packs])
  const m = picked?.measures
  const chip = (key: string, value: number | undefined) => <Chip>{t('draws.carcass.chip.' + key, value === undefined ? '–' : String(Math.round(value)))}</Chip>
  return (
    <>
      {chip('width', m?.width)}
      {chip('height', m?.height)}
      {chip('depth', m?.depth)}
      {chip('panel', packs.kitchen.panel)}
      {m?.plinth !== undefined && chip('plinth', m.plinth)}
    </>
  )
}

/** Left lane: the cabinets of the open variant, one row each, named by what they are; picking one selects it. */
export function CarcassList({ variant, packs, library, selection, onSelect }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; selection: Selection; onSelect: (selection: Selection) => void
}) {
  if (!variant) return null
  const rows = variant.zones.map((zone, z) => ({
    zone, z, items: parseSegments(zone.segments).map((segment, i) => {
      const cabinet = cabinetFor(zone, i, library, packs.kitchen)
      return { i, name: titleOf(cabinet, packs), width: segment.width, code: segment.code || cabinet.kind }
    }),
  }))
  if (!rows.some((r) => r.items.length)) return <Hint>{t('draws.carcass.none')}</Hint>
  const list = (z: number, items: (typeof rows)[number]['items']) =>
    items.map((item) => (
      <LaneRow key={`${z}-${item.i}`} letters={item.code.slice(0, 2).toUpperCase()} label={item.name} trailing={t('draws.width.mm', item.width)}
        selected={selection.zone === z && selection.segment === item.i} onClick={() => onSelect({ zone: z, segment: item.i })} />
    ))
  return (
    <>
      {rows.map(({ zone, z, items }) =>
        rows.length > 1 ? (
          <Fold key={z} label={zone.name || t('draws.zone.default', z + 1)} note={items.length}>{list(z, items)}</Fold>
        ) : (
          <div key={z}>{list(z, items)}</div>
        ),
      )}
    </>
  )
}

/** Right lane "Maße": the measures in force, the shelf count and the pack's construction values. */
export function CarcassPanel({ variant, packs, library, selection, editing }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; selection: Selection; editing: Editing
}) {
  const picked = useMemo(() => pickedOf(variant, selection, library, packs), [variant, selection, library, packs])
  const { raws, index: v, apply } = editing
  const pack = packs.kitchen
  const construction = pack.construction ?? {}
  const value = (n: number | undefined) => <ValueText>{n === undefined ? t('draws.carcass.open') : `${n} mm`}</ValueText>
  const row = (key: string, n: number | undefined, path: string) => (
    <FieldRow key={key} label={t('draws.carcass.' + key)} sub={atomOf(path)}>{value(n)}</FieldRow>
  )
  const m = picked?.measures
  const z = selection.zone, i = selection.segment
  const shelved = picked && m && !isOpening(picked.cabinet, pack)
  const limit = m ? shelfLimit(m.height, pack) : 0
  return (
    <>
      <Fold label={t('draws.carcass.measures')}>
        {picked && m ? (
          <>
            <MeasureField label={t('draws.field.width')} value={m.width} range={limits.width} onCommit={(n) => n !== undefined && apply(edit.setWidth(raws, v, z, i, n))} />
            <MeasureField label={t('draws.field.height')} value={m.height} range={limits.height} onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'height', n))} />
            <MeasureField label={t('draws.field.depth')} value={m.depth} range={limits.depth} onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'depth', n))} />
            {shelved && (
              <FieldRow label={t('draws.carcass.shelves')}>
                <Stepper value={shelvesFor(picked.cabinet, pack, variant?.heights.carcass)} min={0} max={limit} label={t('draws.carcass.shelves')} unit={t('draws.carcass.shelves.unit')}
                  onChange={(n) => apply(edit.setShelves(raws, v, z, i, n, defaultShelves(picked.cabinet, m.height, pack)))} />
              </FieldRow>
            )}
          </>
        ) : (
          <Hint>{t('draws.carcass.pick')}</Hint>
        )}
      </Fold>
      <Fold label={t('draws.carcass.construction')}>
        {row('panel', pack.panel, 'panel')}
        {row('back', pack.back, 'back')}
        {m?.plinth !== undefined && <FieldRow label={t('draws.carcass.plinth')}>{value(m.plinth)}</FieldRow>}
        {row('groove', construction.grooveOffset, 'construction.grooveOffset')}
        {row('allowance', construction.backAllowance, 'construction.backAllowance')}
        {row('play', construction.shelfPlay, 'construction.shelfPlay')}
        {row('setback', construction.shelfSetback, 'construction.shelfSetback')}
      </Fold>
    </>
  )
}
