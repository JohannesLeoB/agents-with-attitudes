// Korpus: the construction view of the one cabinet picked in the open variant.
// Center draws its real parts (sides, bottom, top, back, shelves) in iso or front view; the lanes list the cabinets and hold the measures.
import { type ReactNode, useMemo } from 'react'
import { Chip, Fold, FieldRow, Hint, LaneRow, NumberField, Placeholder, Stepper, Surface, ValueText } from '../../chrome'
import { t } from '../../core/texts'
import { board, extent, type SheetItem, type ViewSpec } from './composer'
import * as edit from './edits'
import { defaultShelves, generate } from './kitchen'
import type { Cabinet, KitchenSpec, LibraryCabinet, Part, Variant } from './model'
import { cabinetFor, parseSegments } from './plan'
import { atomOf, type IsoStyle, type Packs } from './setup'
import type { Editing } from './configure'
import type { Selection } from './work'

const scale = 10
const isoWorld = 140

/** The picked cabinet with its measures as they are drawn, or why it cannot be drawn. */
export interface Carcass {
  cabinet: Cabinet
  parts: Part[]
  width: number
  height: number
  depth: number
  shelves: number
}

/** Generates the carcass parts of one cabinet alone: no fronts, worktop or appliances. */
export function carcassOf(variant: Variant | undefined, selection: Selection, library: LibraryCabinet[], packs: Packs): Carcass | { error: string } | undefined {
  const zone = variant?.zones[selection.zone]
  if (!zone || !parseSegments(zone.segments)[selection.segment]) return undefined
  try {
    const cabinet = cabinetFor(zone, selection.segment, library, packs.kitchen)
    const spec: KitchenSpec = { runs: [{ origin: { x: 0, y: 0 }, turn: 0, items: [cabinet] }], worktop: false, plinth: true, wall: true, prefix: 'k' }
    const parts = generate(spec, packs.kitchen, { construct: true }).parts
    const left = parts.find((p) => p.id.endsWith('p0')), right = parts.find((p) => p.id.endsWith('p1'))
    if (!left || !right) return { error: t('draws.carcass.unsupported') }
    const height = left.h
    return { cabinet, parts, width: right.x + right.w - left.x, height, depth: left.d, shelves: cabinet.shelves ?? defaultShelves(height, packs.kitchen) }
  } catch (error) {
    return { error: t('draws.plan.drawingFailed', (error as Error).message) }
  }
}

const drawn = (found: ReturnType<typeof carcassOf>): found is Carcass => !!found && !('error' in found)

/** The carcass in iso or front view at the center. */
export function CarcassCanvas({ variant, packs, library, style, selection, mode, render }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; style: { view: ViewSpec; iso: IsoStyle }; selection: Selection
  mode: 'iso' | 'front'; render: (items: SheetItem[]) => ReactNode
}) {
  const found = useMemo(() => carcassOf(variant, selection, library, packs), [variant, selection, library, packs])
  const picture = useMemo(() => {
    if (!drawn(found)) return undefined
    const tpl = packs.template
    if (mode === 'iso') {
      const composed = board(found.parts, packs, [{ view: 'iso', x: 0, y: 0, w: isoWorld, h: isoWorld, dims: false }], style.view, style.iso)
      return { items: composed.items, world: { x: 0, y: 0, w: isoWorld, h: isoWorld } }
    }
    const e = extent(found.parts, 'front')
    const w = Math.max(e.w, 0) / scale + 2 * tpl.band + 2 * tpl.chainOffset + 2 * tpl.chainStep
    const h = (Math.max(e.h, 0) + Math.max(0, e.y)) / scale + 2 * tpl.band + 2 * tpl.chainOffset + 2 * tpl.chainStep
    const composed = board(found.parts, packs, [{ view: 'front', x: 0, y: 0, w, h, scale, dims: true }], style.view, style.iso)
    return { items: composed.items, world: { x: 0, y: 0, w, h } }
  }, [found, packs, style, mode])
  if (!found) return <Placeholder text={t('draws.carcass.pick')} />
  if (!drawn(found)) return <Hint>{found.error}</Hint>
  if (!picture) return null
  return (
    <Surface world={picture.world} fitKey={`${variant?.id}-${mode}-${picture.world.w}-${picture.world.h}`}>
      {render(picture.items)}
    </Surface>
  )
}

/** Foot of the center lane: the measures as quiet chips; empty where unknown. */
export function CarcassFoot({ variant, packs, library, selection }: { variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; selection: Selection }) {
  const found = useMemo(() => carcassOf(variant, selection, library, packs), [variant, selection, library, packs])
  const known = drawn(found) ? found : undefined
  const mm = (value: number | undefined) => (value === undefined ? '–' : String(Math.round(value)))
  return (
    <>
      <Chip>{t('draws.carcass.chip.width', mm(known?.width))}</Chip>
      <Chip>{t('draws.carcass.chip.height', mm(known?.height))}</Chip>
      <Chip>{t('draws.carcass.chip.depth', mm(known?.depth))}</Chip>
      <Chip>{t('draws.carcass.chip.panel', mm(packs.kitchen.panel))}</Chip>
      <Chip>{t('draws.carcass.chip.plinth', mm(packs.kitchen.heights?.plinth))}</Chip>
    </>
  )
}

/** Left lane: the cabinets of the open variant, one row each; picking one selects it. */
export function CarcassList({ variant, packs, library, selection, onSelect }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; selection: Selection; onSelect: (selection: Selection) => void
}) {
  if (!variant) return null
  const rows = variant.zones.map((zone, z) => ({
    zone, z, items: parseSegments(zone.segments).map((segment, i) => {
      const cabinet = cabinetFor(zone, i, library, packs.kitchen)
      return { i, name: cabinet.name ?? packs.kitchen.kinds[cabinet.kind]?.name ?? '', width: segment.width, code: segment.code || cabinet.kind }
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

/** Right lane "Maße": the typed measures, the shelf count and the pack's construction values. */
export function CarcassPanel({ variant, packs, library, selection, editing }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; selection: Selection; editing: Editing
}) {
  const found = useMemo(() => carcassOf(variant, selection, library, packs), [variant, selection, library, packs])
  const { raws, index: v, apply } = editing
  const z = selection.zone, i = selection.segment
  const zone = variant?.zones[z]
  const segment = zone ? parseSegments(zone.segments)[i] : undefined
  const pack = packs.kitchen
  const known = drawn(found) ? found : undefined
  const override = zone?.overrides[i] ?? {}
  const construction = pack.construction ?? {}
  const row = (key: string, n: number | undefined, path: string) => (
    <FieldRow key={key} label={t('draws.carcass.' + key)} sub={atomOf(path)}>
      <ValueText>{n === undefined ? '–' : `${n} mm`}</ValueText>
    </FieldRow>
  )
  return (
    <>
      <Fold label={t('draws.carcass.measures')}>
        {segment && known ? (
          <>
            <FieldRow label={t('draws.field.width')}>
              <NumberField label={t('draws.field.width')} value={segment.width} unit="mm" onCommit={(n) => n && apply(edit.setWidth(raws, v, z, i, n))} />
            </FieldRow>
            <FieldRow label={t('draws.field.height')}>
              <NumberField label={t('draws.field.height')} value={override.height} placeholder={Math.round(known.height)} unit="mm"
                onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'height', n))} />
            </FieldRow>
            <FieldRow label={t('draws.field.depth')}>
              <NumberField label={t('draws.field.depth')} value={override.depth} placeholder={Math.round(known.depth)} unit="mm"
                onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'depth', n))} />
            </FieldRow>
            <FieldRow label={t('draws.carcass.shelves')}>
              <Stepper value={known.shelves} min={0} label={t('draws.carcass.shelves')} onChange={(n) => apply(edit.setShelves(raws, v, z, i, n))} />
            </FieldRow>
          </>
        ) : (
          <Hint>{t('draws.carcass.pick')}</Hint>
        )}
      </Fold>
      <Fold label={t('draws.carcass.construction')}>
        {row('panel', pack.panel, 'panel')}
        {row('back', pack.back, 'back')}
        {row('plinth', pack.heights?.plinth, 'heights.plinth')}
        {row('groove', construction.grooveOffset, 'construction.grooveOffset')}
        {row('allowance', construction.backAllowance, 'construction.backAllowance')}
        {row('play', construction.shelfPlay, 'construction.shelfPlay')}
        {row('setback', construction.shelfSetback, 'construction.shelfSetback')}
      </Fold>
    </>
  )
}
