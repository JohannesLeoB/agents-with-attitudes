// Korpus: the construction view of the one cabinet picked in the open variant.
// Center draws its real parts (sides, bottom, top, back, shelves) in iso or front view; the lanes list the cabinets and hold the measures.
import { type ReactNode, useMemo } from 'react'
import { Chip, FieldRow, Fold, Hint, LaneRow, Placeholder, Stepper, Surface, ValueText } from '../../chrome'
import { t } from '../../core/texts'
import { board, frontWorld, onPaper, type SheetItem, type ViewSpec } from './composer'
import * as edit from './edits'
import { isOpening, shelfLimit, shelvesFor, SizeError } from './kitchen'
import { type CabinetMeasures, MeasureField, measuresOf } from './measure'
import type { Cabinet, KindSetup, LibraryCabinet, Part, Variant } from './model'
import { cabinetFor, cabinetParts, cabinetTitle, parseSegments, shelfFallback } from './plan'
import type { IsoStyle, Packs } from './setup'
import type { Editing } from './configure'
import type { Selection } from './work'

const scale = 10
const isoWorld = 140

/** The cabinet picked in the open variant with everything the lanes need; drawing it is a separate step that may fail. */
export interface Picked {
  cabinet: Cabinet
  kind: KindSetup | undefined
  measures: CabinetMeasures | undefined
  title: string
  z: number
  i: number
}

export function pickedOf(variant: Variant | undefined, selection: Selection, library: LibraryCabinet[], packs: Packs): Picked | undefined {
  const zone = variant?.zones[selection.zone]
  const segment = zone && parseSegments(zone.segments)[selection.segment]
  if (!variant || !zone || !segment) return undefined
  const cabinet = cabinetFor(zone, selection.segment, library, packs.kitchen)
  return {
    cabinet, kind: packs.kitchen.kinds[cabinet.kind], title: cabinetTitle(cabinet, packs.kitchen), z: selection.zone, i: selection.segment,
    measures: measuresOf(cabinet, segment.width, packs.kitchen, variant.heights),
  }
}

/** The carcass parts of the picked cabinet, or why it cannot be drawn. */
export function carcassParts(variant: Variant, picked: Picked, packs: Packs): Part[] | { error: string } {
  try {
    const parts = cabinetParts(picked.cabinet, packs.kitchen, variant.heights)
    return parts.length ? parts : { error: t('draws.carcass.unsupported') }
  } catch (error) {
    return { error: error instanceof SizeError ? t('draws.carcass.' + error.code) : t('draws.carcass.unsupported') }
  }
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
    if (mode === 'iso') return onPaper(board(parts, packs, [{ view: 'iso', x: 0, y: 0, w: isoWorld, h: isoWorld, dims: false }], style.view, style.iso).items, packs)
    const { w, h } = frontWorld(parts, packs, scale)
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

/** Foot of the center lane: the measures in force as quiet chips; empty where unknown. */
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
      return { i, name: cabinetTitle(cabinet, packs.kitchen), width: segment.width, code: segment.code || cabinet.kind }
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
  const row = (key: string, n: number | undefined) => <FieldRow key={key} label={t('draws.carcass.' + key)}>{value(n)}</FieldRow>
  const m = picked?.measures
  const z = selection.zone, i = selection.segment
  const shelved = picked && m && !isOpening(picked.cabinet, pack)
  const limit = m ? shelfLimit(m.height, pack) : 0
  return (
    <>
      <Fold label={t('draws.carcass.measures')}>
        {picked && m ? (
          <>
            <MeasureField label={t('draws.field.width')} value={m.width} least={edit.least.width} onCommit={(n) => n !== undefined && apply(edit.setWidth(raws, v, z, i, n))} />
            <MeasureField label={t('draws.field.height')} value={m.height} least={edit.least.height} onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'height', n))} />
            <MeasureField label={t('draws.field.depth')} value={m.depth} least={edit.least.depth} onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'depth', n))} />
            {shelved && (
              <FieldRow label={t('draws.carcass.shelves')}>
                <Stepper value={shelvesFor(picked.cabinet, pack, variant?.heights.carcass)} min={0} max={limit} label={t('draws.carcass.shelves')} unit={t('draws.carcass.shelves.unit')}
                  onChange={(n) => apply(edit.setShelves(raws, v, z, i, n, shelfFallback(variant!.zones[z], i, picked.cabinet, m.height, pack)))} />
              </FieldRow>
            )}
          </>
        ) : (
          <Hint>{t('draws.carcass.pick')}</Hint>
        )}
      </Fold>
      <Fold label={t('draws.carcass.construction')}>
        {row('panel', pack.panel)}
        {row('back', pack.back)}
        {m?.plinth !== undefined && <FieldRow label={t('draws.carcass.plinth')}>{value(m.plinth)}</FieldRow>}
        {row('groove', construction.grooveOffset)}
        {row('allowance', construction.backAllowance)}
        {row('play', construction.shelfPlay)}
        {row('setback', construction.shelfSetback)}
      </Fold>
    </>
  )
}
