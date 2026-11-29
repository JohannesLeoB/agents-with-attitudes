// The configurator: the selected zone drawn large with its cabinets to pick, and the panel that changes the picked cabinet.
import { Fragment, type ReactNode, useEffect, useMemo, useState } from 'react'
import { Buttons, Choice, Slider, Toggle, FieldRow, FieldStack, Fold, Hint, NumberField, PickBox, PickName, Segmented, Stepper, Surface, SymbolButton, TextButton, TextField, type Box } from '../../chrome'
import { named, t, tn } from '../../core/texts'
import { board, frontWorld, onPaper, type SheetItem } from './composer'
import * as edit from './edits'
import { cabinetSize, frontLeaves, generate, make, shelfLimit, shelvesFor } from './kitchen'
import { drawerSystems, ownTypes, runnerFor, systemMinFront } from './catalogue'
import { stashDatasets, stashItems } from '../../core/bridge'
import type { StashContent, StashDataset } from '../../../shared/stash_record'
import { notify } from '../../core/notices'
import { flawsOf, markFlaws } from './problems'
import { flawColor } from './sheet'
import { splitFromName, type Cabinet, type CabinetKind, type Compartment, type CompartmentKind, type LibraryCabinet, type Split, type KitchenSetup, type Variant, type VariantHeights } from './model'
import { cabinetFor, cabinetTitle, kitchenSpec, lookOf, parseSegments, shelfFallback } from './plan'
import type { IsoStyle, Packs } from './setup'
import type { ViewSpec } from './composer'

// Measures of a cabinet and of the kitchen: every field shows the value that is in force.
// The chain is always: typed on the cabinet, else typed on the variant, else the pack (draws_setup.json layers).
/** The three kitchen heights of a variant: its own where typed, else the pack's. */
function kitchenHeights(own: VariantHeights, setup: KitchenSetup): Record<'plinth' | 'carcass' | 'worktop', number> {
  return {
    plinth: own.plinth ?? setup.heights.plinth,
    carcass: own.carcass ?? setup.heights.cabinet,
    worktop: own.worktop ?? setup.heights.worktop,
  }
}

export interface CabinetMeasures { width: number; height: number; depth: number; plinth?: number }

/** What a cabinet is made of in mm. `plinth` only for cabinets that stand on the floor. */
export function measuresOf(cab: Cabinet, width: number, setup: KitchenSetup, own: VariantHeights): CabinetMeasures | undefined {
  const kind = setup.kinds[cab.kind]
  if (!kind) return undefined
  const size = cabinetSize(cab, kind, width, own.carcass)
  return { width, height: size.h, depth: size.d, plinth: kind.mount === 'floor' ? kitchenHeights(own, setup).plinth : undefined }
}

/** A field row with the value in force. Emptying it takes the inherited value over; something invalid brings the shown value back. */
export function MeasureField({ label, value, field, open, travel, onCommit }: {
  label: string
  /** Empty where the pack does not know the value yet. */
  value: number | undefined
  /** Shown in the empty field. */
  open?: string
  /** With a travel the value also has a slider over it; the field still takes any value above 0. */
  travel?: { min: number; max: number }
  /** What is typed: any value above 0, or from 0 where 0 means none (plinth, worktop, groove). */
  field: string
  onCommit: (value: number | undefined) => void
}) {
  const positive = edit.isPositive(field)
  if (travel && value !== undefined) return <Slider label={label} min={travel.min} max={travel.max} value={value} unit="mm" commit="release" onChange={(next) => onCommit(Math.round(next))} />
  return (
    <FieldRow label={label}>
      <NumberField label={label} value={value} placeholder={open} unit="mm" above={positive ? 0 : undefined} min={positive ? undefined : 0} onCommit={onCommit} />
    </FieldRow>
  )
}

export interface Selection { zone: number; segment: number }

/** The article of an appliance Fach, picked from a catalogue of the Stash: first the dataset, then the entry. */
function CatalogueArticle({ article, onPick }: { article?: { dataset: string; id: string; name: string }; onPick: (article: { dataset: string; id: string; name: string } | undefined) => void }) {
  const [datasets, setDatasets] = useState<StashDataset[]>([])
  const [dataset, setDataset] = useState(article?.dataset ?? '')
  const [content, setContent] = useState<StashContent | undefined>()
  useEffect(() => { void stashDatasets().then(setDatasets) }, [])
  useEffect(() => {
    if (!dataset) return setContent(undefined)
    let live = true
    void stashItems(dataset).then((found) => live && setContent(found))
    return () => void (live = false)
  }, [dataset])
  const title = content?.fields.find((f) => f.role === 'title') ?? content?.fields[0]
  const nameOf = (item: StashContent['items'][number]) => String(item.values[title?.id ?? ''] ?? item.id)
  return (
    <>
      <FieldRow label={t('draws.fit.catalogue')}>
        <Choice value={dataset} text={t('draws.fit.choose')} onChange={setDataset} options={datasets.map((d) => [d.id, d.name] as [string, string])} />
      </FieldRow>
      <FieldRow label={t('draws.fit.article')}>
        <Choice value={article?.dataset === dataset ? article.id : ''} text={article?.name ?? t('draws.fit.choose')}
          onChange={(id) => { const item = content?.items.find((x) => x.id === id); if (item) onPick({ dataset, id, name: nameOf(item) }) }}
          options={(content?.items ?? []).map((item) => [item.id, nameOf(item)] as [string, string])} />
      </FieldRow>
    </>
  )
}

/** One click: the cabinet as it is defined (type, measures, Fächer) becomes a type of the catalogue, listed in the library. */
function addType(cabinet: Cabinet, width: number, measures: CabinetMeasures | undefined, fits: Compartment[], pack: KitchenSetup) {
  const fromFronts = (cabinet.fronts ?? []).flatMap((front): Compartment[] => {
    const height = front.height
    switch (front.type) {
      case 'drawers': return [{ kind: 'drawer', count: front.count ?? 1, height }]
      case 'door': case 'glass': return [{ kind: 'shelves', count: cabinet.shelves ?? 1, height }]
      case 'appliance': return [{ kind: 'appliance', count: 1, appliance: front.appliance, height }]
      default: return [{ kind: 'open', count: 1, height }]
    }
  })
  const name = `${cabinetTitle(cabinet, pack)} ${Math.round(width)}`
  ownTypes.set((state) => ({
    types: [...state.types, { id: crypto.randomUUID(), name, kind: cabinet.kind, width, height: measures?.height, depth: measures?.depth, fits: fits.length ? fits : fromFronts }],
  }))
  notify(t('draws.catalogue.added', name))
}

/** The travel of a slider over a measure: from half the smallest size the pack knows to twice the largest. Only the gesture's reach; the field takes any value. */
const reach = (sizes: number[]) => ({ min: Math.max(1, Math.round(Math.min(...sizes) / 2)), max: Math.round(Math.max(...sizes) * 2) })

/** A stepper's upper end; none where nothing physical stops the count. */
const finite = (limit: number) => (Number.isFinite(limit) ? limit : undefined)

const scale = 10

/** The zones that form one kitchen with the zone picked: itself, or the chain of zones joined round corners (an L-kitchen) it belongs to. */
function jointZones(variant: Variant, zone: number): number[] {
  let first = zone
  while (first > 0 && variant.zones[first].join) first--
  const members = [first]
  for (let next = first + 1; next < variant.zones.length && variant.zones[next].join; next++) members.push(next)
  return members
}

/** Draws the front view of the picked zone at 1:10 with a transparent pick area over every cabinet. Zones joined into an L-kitchen are drawn side by side, each its own wall. */
export function ConfiguratorCanvas({ variant, packs, library, style, selection, onSelect, render }: {
  variant: Variant; packs: Packs; library: LibraryCabinet[]; style: { view: ViewSpec; iso: IsoStyle }; selection: Selection
  onSelect: (selection: Selection) => void; render: (items: SheetItem[]) => ReactNode
}) {
  const zone = variant.zones[selection.zone]
  const members = zone ? jointZones(variant, selection.zone) : []
  const drawn = useMemo(() => {
    if (!zone) return undefined
    try {
      const items: SheetItem[] = []
      const picks: { zone: number; index: number; box: Box }[] = []
      const names = new Map<string, string>()
      const flawed = new Set<string>()
      let left = 0, height = 0
      for (const member of members) {
        const own = variant.zones[member]
        const spec = kitchenSpec(own, library, packs.kitchen, 'z' + member, variant.heights, lookOf(variant))
        if (!spec) continue
        const made = generate(spec, packs.kitchen)
        const { w, h } = frontWorld(made.parts, packs, scale)
        const composed = board(made.parts, packs, [{ view: 'front', x: left, y: 0, w, h, scale, dims: true }], style.view, style.iso)
        // A cabinet with a problem stays drawn, with a frame in the signal colour.
        const flaws = flawsOf(made.problems, own, member, packs, library)
        items.push(...composed.items, ...markFlaws(composed.items, flaws, 'z' + member, flawColor, packs.sheet.thick))
        flaws.forEach((f) => flawed.add(`${member}-${f.segment}`))
        const pattern = new RegExp('^z' + member + 'r\\d+c(\\d+)')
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
        boxes.forEach((box, index) => {
          picks.push({ zone: member, index, box })
          names.set(`${member}-${index}`, cabinetTitle(cabinetFor(own, index, library, packs.kitchen), packs.kitchen))
        })
        left += w
        height = Math.max(height, h)
      }
      if (!items.length) return { items: [], picks, names, flawed, world: { x: 0, y: 0, w: 400, h: 300 } }
      // The drawing sits on the same paper card as Korpus.
      const card = onPaper([{ t: 'rect', x: 0, y: 0, w: left, h: height, fill: packs.ci.paper }, ...items], packs)
      return { items: card.items, picks, names, world: card.world, flawed }
    } catch (error) {
      return { error: t('draws.plan.drawingFailed', (error as Error).message) }
    }
  }, [variant, selection.zone, packs, library, style])
  if (!drawn) return null
  if ('error' in drawn) return <Hint>{drawn.error}</Hint>
  return (
    <Surface world={drawn.world} fitKey={`${variant.id}-${members.join('+')}-${drawn.world.w}`} poseKey={`configurator-${variant.id}-${members.join('+')}`}
      onPick={(pick) => {
        const [z, i] = (pick ?? '').split('-').map(Number)
        if (pick !== undefined && Number.isFinite(z) && Number.isFinite(i)) onSelect({ zone: z, segment: i })
      }}>
      {render(drawn.items)}
      {drawn.picks.map(({ zone: z, index, box }) => {
        const key = `${z}-${index}`
        return (
          <g key={key}>
            <PickBox id={key} box={box} selected={z === selection.zone && index === selection.segment} />
            <PickName box={box}>{drawn.flawed.has(key) ? t('draws.problem.name', drawn.names.get(key) ?? '') : drawn.names.get(key) ?? ''}</PickName>
          </g>
        )
      })}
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
export function SegmentPanel({ variant, packs, library, selection, onSelect, editing, widths, snaps }: {
  variant: Variant; packs: Packs; library: LibraryCabinet[]; selection: Selection; onSelect: (selection: Selection) => void
  editing: Editing; widths: number[]; snaps: { width: number[]; height: number[]; depth: number[] }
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
  const stockKind = segment ? cabinetFor({ ...zone, overrides: [] }, i, library, pack).kind : pack.defaultKind
  const kindSetup = cabinet ? pack.kinds[cabinet.kind] : undefined
  const splits: Split[] = [{ t: 'door' }, { t: 'pair' }, { t: 'glass' }, { t: 'drawerDoor' },
    ...Object.keys(pack.drawer.counts).map(Number).filter((n) => n > 0).sort((a, b) => a - b).map((n) => ({ t: 'drawers', n }) as Split)]
  const fronts = cabinet ? cabinet.fronts ?? (make(kindSetup?.front ?? '', pack) ? [make(kindSetup?.front ?? '', pack)!] : []) : []
  const hinged = fronts.some((f) => f.type === 'door' || f.type === 'glass')
  const fits = zone?.compartments[i] ?? []
  const fitKinds: CompartmentKind[] = ['drawer', 'shelves', 'open', 'appliance', 'panel']
  const applianceKeys = Object.keys(pack.appliance)
  const measures = cabinet ? measuresOf(cabinet, segment.width, pack, variant.heights) : undefined
  const kitchen = kitchenHeights(variant.heights, pack)
  const leaves = cabinet ? frontLeaves(cabinet, pack, variant.heights) : []
  // A drawer needs runners of a nominal length: the pack's runners say which fits the inside depth, as a hint.
  const drawered = leaves.some((leaf) => leaf.type === 'drawers')
  const inside = (measures?.depth ?? 0) - (variant.heights.back ?? pack.back)
  const drawerFit = fits.find((f) => f.kind === 'drawer')
  const runner = drawered ? runnerFor(inside, drawerFit?.system) : undefined
  // The drawer count that follows the Fach's height: the most drawers whose smallest front still has the pack's smallest drawer height.
  const drawerCount = (() => {
    if (!measures) return undefined
    const room = fits.find((f) => f.kind === 'drawer')?.height ?? measures.height
    const best = Object.keys(pack.drawer.counts).map(Number).filter((n) => {
      const names = pack.drawer.counts[String(n)]
      const total = names.reduce((sum, name) => sum + (pack.drawer.split[name] ?? 0), 0)
      const least = Math.min(...names.map((name) => pack.drawer.split[name] ?? 0))
      return total > 0 && (room * least) / total >= (systemMinFront(drawerFit?.system) ?? pack.drawer.min)
    }).sort((a, b) => b - a)[0]
    return best
  })()
  const hingeNow = override.hinge ?? fronts.find((f) => f.side)?.side ?? (segment && segment.width >= pack.door.pairFrom ? 'pair' : pack.door.side)
  /** The stepper of a counted compartment: shelves follow the cabinet's one shelf count, drawers their own. */
  const counted = (fit: Compartment, k: number) => {
    if (fit.kind !== 'drawer' && fit.kind !== 'shelves') return null
    const shelves = fit.kind === 'shelves' && cabinet && measures
    const label = t('draws.fit.' + fit.kind + '.name')
    return shelves ? (
      <Stepper value={shelvesFor(cabinet, pack, variant.heights.carcass)} min={0} max={finite(shelfLimit(measures.height, pack))} label={label} unit={t('draws.carcass.shelves.unit')}
        onChange={(count) => apply(edit.setShelves(raws, v, z, i, count, shelfFallback(zone, i, cabinet, measures.height, pack)))} />
    ) : (
      <Stepper value={fit.count} min={1} label={label} onChange={(count) => apply(edit.stepCompartment(raws, v, z, i, k, count - fit.count))} />
    )
  }
  const choices = Object.keys(pack.kinds).map((kind) => [kind, pack.kinds[kind].name] as [string, string])

  return (
    <>
      <Fold label={t('draws.zone')} note={variant.zones.length > 1 ? variant.zones.length : undefined}>
        {variant.zones.length > 1 ? (
          <FieldRow label={t('draws.zone')}>
            <Segmented value={String(z)} options={variant.zones.map((zz, k) => [String(k), zz.name || String(k + 1)] as [string, string])}
              onChange={(id) => onSelect({ zone: Number(id), segment: 0 })} />
          </FieldRow>
        ) : null}
        <FieldStack>
          <TextField label={t('draws.zone.name')} value={zone?.name ?? ''} placeholder={t('draws.zone.default', z + 1)} onCommit={(text) => apply(edit.setZoneName(raws, v, z, text.trim()))} />
          {z > 0 && (
            <FieldRow label={t('draws.zone.join')} sub={t('draws.zone.join.sub')}>
              <Toggle on={!!zone?.join} label={t('draws.zone.join')} onChange={(on) => apply(edit.setJoin(raws, v, z, on))} />
            </FieldRow>
          )}
        </FieldStack>
        <Buttons>
          <TextButton icon="plus" onClick={() => apply(edit.addZone(raws, v), { zone: variant.zones.length, segment: 0 })}>{t('draws.zone.add')}</TextButton>
          {variant.zones.length > 1 ? (
            <TextButton icon="trash" onClick={() => apply(edit.removeZone(raws, v, z), { zone: Math.max(0, z - 1), segment: 0 })}>{t('draws.zone.remove')}</TextButton>
          ) : null}
        </Buttons>
      </Fold>
      <Fold label={t('draws.kitchen.heights')}>
        {(['plinth', 'carcass', 'worktop'] as const).map((key) => (
          <MeasureField key={key} label={t('draws.kitchen.' + key)} value={kitchen[key]} field={key} onCommit={(value) => apply(edit.setOwn(raws, v, key, value))} />
        ))}
      </Fold>
      {segment && cabinet ? (
        <Fold label={t('draws.inspector.segment', i + 1)}>
          <Slider label={t('draws.field.width')} min={reach(snaps.width).min} max={reach(snaps.width).max} value={segment.width} unit="mm" commit="release" onChange={(value) => apply(edit.setWidth(raws, v, z, i, Math.round(value)))} />
          <FieldRow label={t('draws.field.width.usual')}>
            <Choice value={String(segment.width)} text="" label={t('draws.field.width.usual')} onChange={(id) => apply(edit.setWidth(raws, v, z, i, Number(id)))}
              options={widths.map((w) => [String(w), `${w} mm`] as [string, string])} />
          </FieldRow>
          <FieldRow label={t('draws.field.type')}>
            <Choice value={cabinet.kind} options={choices}
              onChange={(kind) => apply(edit.setType(raws, v, z, i, kind as CabinetKind, stockKind))} />
          </FieldRow>
          {measures && (
            <>
              <MeasureField label={t('draws.field.height')} value={measures.height} field="height" travel={reach(snaps.height)} onCommit={(value) => apply(edit.setMeasure(raws, v, z, i, 'height', value))} />
              <MeasureField label={t('draws.field.depth')} value={measures.depth} field="depth" travel={reach(snaps.depth)} onCommit={(value) => apply(edit.setMeasure(raws, v, z, i, 'depth', value))} />
            </>
          )}
          <FieldRow label={t('draws.field.split')}>
            <Choice value={override.split ? edit.splitName(override.split) : 'own'}
              options={[['own', t('draws.split.own')], ...splits.map((s) => [edit.splitName(s), splitLabel(s)] as [string, string])]}
              onChange={(id) => apply(edit.setSplit(raws, v, z, i, id === 'own' ? undefined : splitFromName(id)))} />
          </FieldRow>
          {hinged ? (
            <FieldRow label={t('draws.field.hinge')}>
              <Segmented value={hingeNow}
                options={[['left', t('draws.hinge.left')], ['right', t('draws.hinge.right')]]}
                onChange={(side) => apply(edit.setHinge(raws, v, z, i, side as 'left' | 'right'))} />
            </FieldRow>
          ) : null}
          <Buttons>
            <SymbolButton help={t('draws.menu.earlier')} icon="previous" onClick={() => { const r = edit.moveCabinet(raws, v, z, i, -1); apply(r.variants, { zone: z, segment: r.selected ?? i }) }} />
            <SymbolButton help={t('draws.menu.later')} icon="next" onClick={() => { const r = edit.moveCabinet(raws, v, z, i, 1); apply(r.variants, { zone: z, segment: r.selected ?? i }) }} />
            <TextButton icon="plus" onClick={() => addType(cabinet, segment.width, measures, fits, pack)}>{t('draws.menu.catalogue')}</TextButton>
            <TextButton icon="copy" onClick={() => { const r = edit.duplicateCabinet(raws, v, z, i); apply(r.variants, { zone: z, segment: r.selected ?? i }) }}>{t('draws.menu.duplicate')}</TextButton>
            <TextButton icon="retry" onClick={() => apply(edit.resetCabinet(raws, v, z, i))}>{t('draws.menu.reset')}</TextButton>
            <TextButton icon="trash" onClick={() => { const r = edit.removeCabinet(raws, v, z, i); apply(r.variants, { zone: z, segment: r.selected ?? 0 }) }}>{t('draws.menu.remove')}</TextButton>
          </Buttons>
        </Fold>
      ) : null}
      {segment && cabinet ? (
        <Fold label={t('draws.cabinet.look')}>
          <FieldRow label={t('draws.look.material.front')}>
            <Choice value={override.materials?.front ?? ''} onChange={(id) => apply(edit.setCabinetMaterial(raws, v, z, i, id || undefined))}
              options={[['', t('draws.look.kitchen')], ...Object.keys(packs.ci.tints).map((key) => [key, named('draws.material.' + key, key)] as [string, string])]} />
          </FieldRow>
          <FieldRow label={t('draws.look.grip')}>
            <Choice value={override.features?.grip ?? ''} onChange={(id) => apply(edit.setCabinetFeature(raws, v, z, i, 'grip', id || undefined))}
              options={[['', t('draws.look.kitchen')], ...(['handle', 'channel', 'push'] as const).map((id) => [id, t('draws.look.grip.' + id)] as [string, string])]} />
          </FieldRow>
          <FieldRow label={t('draws.look.style')}>
            <Choice value={override.features?.style ?? ''} onChange={(id) => apply(edit.setCabinetFeature(raws, v, z, i, 'style', id || undefined))}
              options={[['', t('draws.look.kitchen')], ...(['flat', 'frame', 'glass'] as const).map((id) => [id, t('draws.look.style.' + id)] as [string, string])]} />
          </FieldRow>
          {drawerCount !== undefined && (
            <TextButton icon="retry" onClick={() => apply(edit.setSplit(raws, v, z, i, { t: 'drawers', n: drawerCount }))}>{tn('draws.drawers.smart', drawerCount)}</TextButton>
          )}
        </Fold>
      ) : null}
      {segment && leaves.length > 0 ? (
        <Fold label={t('draws.fronts')} note={leaves.length}>
          {runner && <Hint>{t('draws.runner.fits', runner.name, runner.length, runner.needs)}</Hint>}
          {!runner && drawered && <Hint>{t('draws.runner.none', Math.round(inside))}</Hint>}
          {leaves.map((leaf, k) => (
            <MeasureField key={leaf.index} label={t('draws.front.number', k + 1, t('draws.front.' + leaf.type))} value={Math.round(leaf.height * 10) / 10} field="frontHeight"
              onCommit={(value) => apply(edit.setFrontHeight(raws, v, z, i, leaf.index, value))} />
          ))}
        </Fold>
      ) : null}
      {segment ? (
        <Fold label={t('draws.fits')} note={fits.length || undefined}>
          {fits.map((fit, k) => (
            <Fragment key={k}>
              <FieldRow label={fit.kind === 'appliance' ? t('draws.fit.appliance.name') : t('draws.fit.' + fit.kind + '.name')}>
                {fit.kind === 'appliance' && (
                  <Choice value={fit.appliance ?? ''} text={t('draws.fit.choose')} options={applianceKeys.map((key) => [key, pack.appliance[key].name] as [string, string])}
                    onChange={(key) => apply(edit.setFitAppliance(raws, v, z, i, k, key))} />
                )}
                {counted(fit, k)}
                <SymbolButton help={t('draws.fit.remove')} icon="close" onClick={() => apply(edit.removeCompartment(raws, v, z, i, k))} />
              </FieldRow>
              {fit.kind === 'drawer' && (
                <FieldRow label={t('draws.fit.system')}>
                  <Choice value={fit.system ?? ''} onChange={(id) => apply(edit.setFitSystem(raws, v, z, i, k, id || undefined))}
                    options={[['', t('draws.look.pack')], ...drawerSystems.map((s) => [s.id, s.name] as [string, string])]} />
                </FieldRow>
              )}
              {fit.kind === 'appliance' && (
                <>
                  <CatalogueArticle article={fit.article} onPick={(article) => apply(edit.setFitArticle(raws, v, z, i, k, article))} />
                  <FieldRow label={t('draws.fit.niche.width')}>
                    <NumberField label={t('draws.fit.niche.width')} value={fit.niche?.width} unit="mm" above={0} onCommit={(value) => apply(edit.setFitNiche(raws, v, z, i, k, 'width', value))} />
                  </FieldRow>
                  <FieldRow label={t('draws.fit.niche.height')}>
                    <NumberField label={t('draws.fit.niche.height')} value={fit.niche?.height} unit="mm" above={0} onCommit={(value) => apply(edit.setFitNiche(raws, v, z, i, k, 'height', value))} />
                  </FieldRow>
                </>
              )}
              <FieldRow label={t('draws.fit.height')}>
                <NumberField label={t('draws.fit.height')} value={fit.height} unit="mm" above={0} onCommit={(value) => apply(edit.setFitHeight(raws, v, z, i, k, value))} />
              </FieldRow>
            </Fragment>
          ))}
          <FieldRow label={t('draws.fit.add')}>
            <Choice value={'' as string} text={t('draws.fit.choose')} options={fitKinds.map((kind) => [kind, t('draws.fit.' + kind + '.name')] as [string, string])}
              onChange={(kind) => apply(edit.addCompartment(raws, v, z, i, kind as CompartmentKind, kind === 'appliance' ? applianceKeys[0] : undefined))} />
          </FieldRow>
        </Fold>
      ) : null}
    </>
  )
}
