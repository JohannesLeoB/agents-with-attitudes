// The configurator: the selected zone drawn large with its cabinets to pick, and the panel that changes the picked cabinet.
import { useMemo } from 'react'
import { ChoiceButton, NumberField, SegmentedControl, TextButton, TextField } from '../../../chrome/controls'
import { FieldRow, Fold, Hint } from '../../../chrome/lane'
import { SymbolButton } from '../../../chrome/marks'
import { Surface, type Box } from '../../../chrome/Surface'
import { t, tn } from '../../../core/texts'
import { board, extent, type SheetItem } from './composer'
import * as edit from './edits'
import { generate, make } from './kitchen'
import { cabinetKinds, splitFromName, type CabinetKind, type CompartmentKind, type LibraryCabinet, type Split, type Variant } from './model'
import { cabinetFor, kitchenSpec, parseSegments } from './plan'
import type { IsoStyle, Packs } from './setup'
import type { ViewSpec } from './composer'

export interface Selection { zone: number; segment: number }

const scale = 10

/** Draws one zone's front view at 1:10 with a transparent pick area over every cabinet. */
export function ConfiguratorCanvas({ variant, packs, library, style, selection, onSelect, render }: {
  variant: Variant; packs: Packs; library: LibraryCabinet[]; style: { view: ViewSpec; iso: IsoStyle }; selection: Selection
  onSelect: (selection: Selection) => void; render: (items: SheetItem[]) => React.ReactNode
}) {
  const zone = variant.zones[selection.zone]
  const drawn = useMemo(() => {
    if (!zone) return undefined
    try {
      const spec = kitchenSpec(zone, library, packs.kitchen, 'z' + selection.zone)
      if (!spec) return { items: [], picks: [], names: [] as string[], world: { x: 0, y: 0, w: 400, h: 300 } }
      const parts = generate(spec, packs.kitchen).parts
      const e = extent(parts, 'front')
      const t = packs.template
      const w = Math.max(e.w, 0) / scale + 2 * t.band + 2 * t.chainOffset + 2 * t.chainStep
      const h = (Math.max(e.h, 0) + Math.max(0, e.y)) / scale + 2 * t.band + 2 * t.chainOffset + 2 * t.chainStep
      const composed = board(parts, packs, [{ view: 'front', x: 0, y: 0, w, h, scale, dims: true }], style.view, style.iso)
      const pattern = new RegExp('^z' + selection.zone + 'r\\d+c(\\d+)')
      const boxes = new Map<number, Box>()
      for (const item of composed.items) {
        if (item.t !== 'rect' || !item.id) continue
        const found = pattern.exec(item.id)
        if (!found) continue
        const index = Number(found[1]), now = boxes.get(index)
        const x0 = Math.min(item.x, now?.x ?? Infinity), y0 = Math.min(item.y, now?.y ?? Infinity)
        const x1 = Math.max(item.x + item.w, now ? now.x + now.w : -Infinity), y1 = Math.max(item.y + item.h, now ? now.y + now.h : -Infinity)
        boxes.set(index, { x: x0, y: y0, w: x1 - x0, h: y1 - y0 })
      }
      const names = parseSegments(zone.segments).map((_, index) => cabinetFor(zone, index, library, packs.kitchen).name ?? packs.kitchen.kinds[cabinetFor(zone, index, library, packs.kitchen).kind]?.name ?? '')
      return { items: composed.items, picks: [...boxes.entries()], names, world: { x: 0, y: 0, w, h } }
    } catch (error) {
      return { error: t('draws.plan.drawingFailed', (error as Error).message) }
    }
  }, [zone, selection.zone, packs, library, style])
  if (!drawn) return null
  if ('error' in drawn) return <Hint>{drawn.error}</Hint>
  return (
    <Surface world={drawn.world} fitKey={`${variant.id}-${selection.zone}-${drawn.world.w}`}
      onPick={(pick) => { if (pick !== undefined) onSelect({ zone: selection.zone, segment: Number(pick) }) }}>
      {render(drawn.items)}
      {drawn.picks.map(([index, box]) => (
        <g key={index}>
          <rect data-pick={index} x={box.x} y={box.y} width={box.w} height={box.h} className={'cabinet-pick' + (index === selection.segment ? ' selected' : '')} />
          <text x={box.x + box.w / 2} y={box.y + box.h - 2} className="cabinet-name" fontSize={Math.min(3.2, box.w / 9)} textAnchor="middle">{drawn.names[index]}</text>
        </g>
      ))}
    </Surface>
  )
}

function splitLabel(split: Split | undefined) {
  if (!split) return t('draws.split.own')
  switch (split.t) {
    case 'drawers': return tn('draws.split.drawers', split.n)
    case 'drawerDoor': return t('draws.split.drawerdoor')
    case 'appliance': return t('draws.fit.appliance')
    default: return t('draws.split.' + split.t)
  }
}

export interface Editing {
  raws: edit.RawVariant[]; index: number; apply: (next: edit.RawVariant[], selection?: Selection) => void
}

/** SegmentPanel and the zone controls: everything about the picked cabinet and its zone. */
export function SegmentPanel({ variant, packs, library, selection, onSelect, editing, widths }: {
  variant: Variant; packs: Packs; library: LibraryCabinet[]; selection: Selection; onSelect: (selection: Selection) => void
  editing: Editing; widths: number[]
}) {
  const { raws, index: v, apply } = editing
  const z = selection.zone
  const zone = variant.zones[z]
  const segments = zone ? parseSegments(zone.segments) : []
  const i = Math.min(selection.segment, segments.length - 1)
  const segment = segments[i]
  const pack = packs.kitchen
  const cabinet = segment ? cabinetFor(zone, i, library, pack) : undefined
  const override = zone?.overrides[i] ?? {}
  const stockKind = segment ? cabinetFor({ ...zone, overrides: [] }, i, library, pack).kind : 'base'
  const kindSetup = cabinet ? pack.kinds[cabinet.kind] : undefined
  const splits: Split[] = [{ t: 'door' }, { t: 'pair' }, { t: 'glass' }, { t: 'drawerDoor' },
    ...Object.keys(pack.drawer.counts).map(Number).filter((n) => n > 1).sort((a, b) => a - b).map((n) => ({ t: 'drawers', n }) as Split)]
  const fronts = cabinet ? cabinet.fronts ?? (make(kindSetup?.front ?? '') ? [make(kindSetup?.front ?? '')!] : []) : []
  const hinged = fronts.some((f) => f.type === 'door' || f.type === 'glass')
  const fits = zone?.compartments[i] ?? []
  const fitKinds: CompartmentKind[] = ['drawer', 'shelves', 'open', 'appliance']
  const choices = cabinetKinds.filter((kind) => pack.kinds[kind]).map((kind) => ({ id: kind, label: pack.kinds[kind].name }))

  return (
    <>
      <Fold label={t('draws.zone')} value={variant.zones.length > 1 ? variant.zones.length : undefined}>
        {variant.zones.length > 1 ? (
          <FieldRow label={t('draws.zone')}>
            <SegmentedControl value={String(z)} choices={variant.zones.map((zz, k) => ({ id: String(k), label: zz.name || String(k + 1) }))}
              onChange={(id) => onSelect({ zone: Number(id), segment: 0 })} />
          </FieldRow>
        ) : null}
        <div className="field-stack">
          <span className="text-caption tone-tertiary">{zone?.name || t('draws.zone.default', z + 1)}</span>
          <TextField label={t('draws.zone')} value={zone?.segments ?? ''} placeholder="600 900sink 600"
            onCommit={(text) => apply(edit.retype(raws, v, z, text))} />
        </div>
        <div className="button-row">
          <TextButton label={t('draws.zone.add')} glyph="plus" onClick={() => apply(edit.addZone(raws, v), { zone: variant.zones.length, segment: 0 })} />
          {variant.zones.length > 1 ? (
            <TextButton label={t('draws.zone.remove')} glyph="trash" onClick={() => apply(edit.removeZone(raws, v, z), { zone: Math.max(0, z - 1), segment: 0 })} />
          ) : null}
        </div>
      </Fold>
      {segment && cabinet ? (
        <Fold label={t('draws.inspector.segment', i + 1)}>
          <FieldRow label={t('draws.field.width')}>
            <NumberField label={t('draws.field.width')} value={segment.width} unit="mm" onCommit={(value) => value && apply(edit.setWidth(raws, v, z, i, value))} />
            <ChoiceButton value={String(segment.width)} label="" onChange={(id) => apply(edit.setWidth(raws, v, z, i, Number(id)))}
              choices={widths.map((w) => ({ id: String(w), label: `${w} mm` }))} />
          </FieldRow>
          <FieldRow label={t('draws.field.type')}>
            <ChoiceButton value={cabinet.kind} choices={choices}
              onChange={(kind) => apply(edit.setType(raws, v, z, i, kind as CabinetKind, stockKind))} />
          </FieldRow>
          <FieldRow label={t('draws.field.height')}>
            <NumberField label={t('draws.field.height')} value={override.height} placeholder={Math.round(cabinet.height ?? kindSetup?.height ?? 0)} unit="mm"
              onCommit={(value) => apply(edit.setMeasure(raws, v, z, i, 'height', value))} />
          </FieldRow>
          <FieldRow label={t('draws.field.depth')}>
            <NumberField label={t('draws.field.depth')} value={override.depth} placeholder={Math.round(cabinet.depth ?? kindSetup?.depth ?? 0)} unit="mm"
              onCommit={(value) => apply(edit.setMeasure(raws, v, z, i, 'depth', value))} />
          </FieldRow>
          <FieldRow label={t('draws.field.split')} last={!hinged}>
            <ChoiceButton value={override.split ? edit.splitName(override.split) : 'own'}
              choices={[{ id: 'own', label: t('draws.split.own') }, ...splits.map((s) => ({ id: edit.splitName(s), label: splitLabel(s) }))]}
              onChange={(id) => apply(edit.setSplit(raws, v, z, i, id === 'own' ? undefined : splitFromName(id)))} />
          </FieldRow>
          {hinged ? (
            <FieldRow label={t('draws.field.hinge')} last>
              <SegmentedControl value={override.hinge ?? (fronts.find((f) => f.side)?.side ?? pack.door.side)}
                choices={[{ id: 'left', label: t('draws.hinge.left') }, { id: 'right', label: t('draws.hinge.right') }]}
                onChange={(side) => apply(edit.setHinge(raws, v, z, i, side as 'left' | 'right'))} />
            </FieldRow>
          ) : null}
          <div className="button-row">
            <TextButton label={t('draws.menu.duplicate')} glyph="copy" onClick={() => { const r = edit.duplicateCabinet(raws, v, z, i); apply(r.variants, { zone: z, segment: r.selected ?? i }) }} />
            <TextButton label={t('draws.menu.reset')} glyph="retry" onClick={() => apply(edit.resetCabinet(raws, v, z, i))} />
            <TextButton label={t('draws.menu.remove')} glyph="trash" onClick={() => { const r = edit.removeCabinet(raws, v, z, i); apply(r.variants, { zone: z, segment: r.selected ?? 0 }) }} />
          </div>
        </Fold>
      ) : null}
      {segment ? (
        <Fold label={t('draws.fits')} value={fits.length || undefined}>
          {fits.map((fit, k) => (
            <FieldRow key={k} label={fit.kind === 'drawer' || fit.kind === 'shelves' ? t('draws.fit.' + fit.kind + '.name') : t('draws.fit.' + fit.kind)}>
              {fit.kind === 'drawer' || fit.kind === 'shelves' ? (
                <>
                  <SymbolButton help="−" glyph="minus" onClick={() => apply(edit.stepCompartment(raws, v, z, i, k, -1))} />
                  <span className="text-body">{fit.count}</span>
                  <SymbolButton help="+" glyph="plus" onClick={() => apply(edit.stepCompartment(raws, v, z, i, k, 1))} />
                </>
              ) : null}
              <SymbolButton help={t('draws.fit.remove')} glyph="close" onClick={() => apply(edit.removeCompartment(raws, v, z, i, k))} />
            </FieldRow>
          ))}
          <FieldRow label={t('draws.fit.add')} last>
            <ChoiceButton value={'' as string} label={t('draws.fit.choose')} choices={fitKinds.map((kind) => ({ id: kind, label: t('draws.fit.' + kind + '.name') }))}
              onChange={(kind) => apply(edit.addCompartment(raws, v, z, i, kind as CompartmentKind))} />
          </FieldRow>
        </Fold>
      ) : null}
    </>
  )
}
