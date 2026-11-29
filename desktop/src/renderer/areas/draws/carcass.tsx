// Korpus: the construction view of the one cabinet picked in the open variant.
// Center draws its real parts (sides, bottom, top, back, shelves) in iso or front view; the lanes list the cabinets and hold the measures.
import { type PointerEvent, type ReactNode, useMemo, useState } from 'react'
import { Chip, FieldRow, Fold, Hint, LaneRow, Placeholder, Stepper, Surface, ValueText } from '../../chrome'
import { t } from '../../core/texts'
import { board, frontWorld, isoProjector, onPaper, type SheetItem, type ViewSpec } from './composer'
import * as edit from './edits'
import { isOpening, shelfLimit, shelvesFor, SizeError } from './kitchen'
import { type CabinetMeasures, MeasureField, measuresOf } from './configure'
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

function pickedOf(variant: Variant | undefined, selection: Selection, library: LibraryCabinet[], packs: Packs): Picked | undefined {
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
function carcassParts(variant: Variant, picked: Picked, packs: Packs): Part[] | { error: string } {
  try {
    const parts = cabinetParts(picked.cabinet, packs.kitchen, variant.heights)
    return parts.length ? parts : { error: t('draws.carcass.unsupported') }
  } catch (error) {
    return { error: error instanceof SizeError ? t('draws.carcass.' + error.code) : t('draws.carcass.unsupported') }
  }
}

type Vec3 = [number, number, number]
/** The sizes the pack knows, to snap to while dragging; the drag is never held by them. */
export interface Snaps { width: number[]; height: number[]; depth: number[] }

/** The twelve edges of a box, drawn over the picture while a handle is dragged. */
function BoxEdges({ box, project }: { box: { min: Vec3; max: Vec3 }; project: (p: Vec3) => [number, number] }) {
  const corner = (x: number, y: number, z: number) => project([x ? box.max[0] : box.min[0], y ? box.max[1] : box.min[1], z ? box.max[2] : box.min[2]])
  const edges: [number[], number[]][] = []
  for (const a of [0, 1]) for (const b of [0, 1]) {
    edges.push([[0, a, b], [1, a, b]], [[a, 0, b], [a, 1, b]], [[a, b, 0], [a, b, 1]])
  }
  return (
    <g className="carcass-preview">
      {edges.map(([from, to], k) => {
        const p = corner(from[0], from[1], from[2]), q = corner(to[0], to[1], to[2])
        return <line key={k} x1={p[0]} y1={p[1]} x2={q[0]} y2={q[1]} />
      })}
    </g>
  )
}

/** Corners and edges of the carcass's bounding box as handles: dragging one moves the box's faces along the axes it touches. Sizes near a pack size snap to it. */
function Handles({ box, project, sizes, snaps, look, onCommit }: {
  box: { min: Vec3; max: Vec3 }; project: (p: Vec3) => [number, number]; sizes: Vec3; snaps: Snaps; look: ViewSpec; onCommit: (sizes: Vec3) => void
}) {
  const [live, setLive] = useState<{ at: [number, number]; sizes: Vec3; box: { min: Vec3; max: Vec3 } } | null>(null)
  // A handle shows where at least one of the faces it touches faces the viewer; the faces turned away carry none.
  const a = (look.azimuth * Math.PI) / 180, e = (look.elevation * Math.PI) / 180
  const toward: Vec3 = [Math.sin(a) * Math.cos(e), Math.cos(a) * Math.cos(e), -Math.sin(e)]
  const facing = (axis: number, sign: number) => sign * toward[axis] < -1e-9
  const signs: Vec3[] = []
  for (const x of [-1, 0, 1]) for (const y of [-1, 0, 1]) for (const z of [-1, 0, 1]) {
    const touched = Math.abs(x) + Math.abs(y) + Math.abs(z)
    const s: Vec3 = [x, y, z]
    if (touched >= 2 && [0, 1, 2].some((axis) => s[axis] !== 0 && facing(axis, s[axis]))) signs.push(s)
  }
  const pointAt = (s: Vec3): Vec3 => [0, 1, 2].map((a) => (s[a] < 0 ? box.min[a] : s[a] > 0 ? box.max[a] : (box.min[a] + box.max[a]) / 2)) as Vec3
  const lists = [snaps.width, snaps.depth, snaps.height]
  const start = (event: PointerEvent<SVGCircleElement>, s: Vec3) => {
    event.stopPropagation()
    const target = event.currentTarget
    target.setPointerCapture(event.pointerId)
    const scale = target.ownerSVGElement!.getScreenCTM()!.a
    const origin = pointAt(s), from = project(origin)
    const unit = [0, 1, 2].map((a) => {
      const moved = project(origin.map((v, i) => (i === a ? v + 1 : v)) as Vec3)
      return [(moved[0] - from[0]) * s[a], (moved[1] - from[1]) * s[a]] as [number, number]
    })
    const down = { x: event.clientX, y: event.clientY }
    const move = (e: globalThis.PointerEvent) => {
      const d: [number, number] = [(e.clientX - down.x) / scale, (e.clientY - down.y) / scale]
      const axes = [0, 1, 2].filter((a) => s[a] !== 0)
      // The drag on the paper is shared among the axes the handle touches, the way a least-squares move would: delta = Jᵀ (J Jᵀ)⁻¹ d.
      let a00 = 0, a01 = 0, a11 = 0
      for (const a of axes) { a00 += unit[a][0] * unit[a][0]; a01 += unit[a][0] * unit[a][1]; a11 += unit[a][1] * unit[a][1] }
      const det = a00 * a11 - a01 * a01
      if (Math.abs(det) < 1e-9) return
      const x0 = (a11 * d[0] - a01 * d[1]) / det, x1 = (a00 * d[1] - a01 * d[0]) / det
      const next = [...sizes] as Vec3
      for (const a of axes) {
        const size = sizes[a] + unit[a][0] * x0 + unit[a][1] * x1
        const px = Math.hypot(unit[a][0], unit[a][1]) * scale
        const tolerance = px > 0 ? 6 / px : 0
        const near = lists[a].filter((c) => Math.abs(c - size) <= tolerance).sort((p, q) => Math.abs(p - size) - Math.abs(q - size))[0]
        next[a] = Math.max(1, Math.round(near ?? size))
      }
      // The box as it would be: a face on the max side moves out by the growth, one on the min side the other way.
      const moved = { min: [...box.min] as Vec3, max: [...box.max] as Vec3 }
      for (const axis of axes) {
        const growth = next[axis] - sizes[axis]
        if (s[axis] > 0) moved.max[axis] += growth; else moved.min[axis] -= growth
      }
      setLive({ at: project(origin), sizes: next, box: moved })
      latest = next
    }
    let latest: Vec3 | undefined
    const up = () => {
      removeEventListener('pointermove', move)
      removeEventListener('pointerup', up)
      setLive(null)
      if (latest && latest.some((v, i) => v !== sizes[i])) onCommit(latest)
    }
    addEventListener('pointermove', move)
    addEventListener('pointerup', up)
  }
  return (
    <g>
      {signs.map((s, k) => {
        const [x, y] = project(pointAt(s))
        const corner = Math.abs(s[0]) + Math.abs(s[1]) + Math.abs(s[2]) === 3
        return <circle key={k} cx={x} cy={y} r={corner ? 1.6 : 1.2} className="carcass-handle" onPointerDown={(event) => start(event, s)} />
      })}
      {live && <BoxEdges box={live.box} project={project} />}
      {live && (
        <text x={live.at[0] + 3} y={live.at[1] - 3} fontSize={4} className="carcass-handle-value">
          {Math.round(live.sizes[0])} × {Math.round(live.sizes[1])} × {Math.round(live.sizes[2])}
        </text>
      )}
    </g>
  )
}

/** The carcass in iso or front view at the center, on paper. A double click in iso shows corners and edges to drag. */
export function CarcassCanvas({ variant, packs, library, style, selection, mode, render, editing, snaps }: {
  variant: Variant | undefined; packs: Packs; library: LibraryCabinet[]; style: { view: ViewSpec; iso: IsoStyle }; selection: Selection
  mode: 'iso' | 'front'; render: (items: SheetItem[]) => ReactNode; editing: Editing; snaps: Snaps
}) {
  const [handles, setHandles] = useState(false)
  const picked = useMemo(() => pickedOf(variant, selection, library, packs), [variant, selection, library, packs])
  const carcass = useMemo(() => {
    if (!variant || !picked) return undefined
    const parts = carcassParts(variant, picked, packs)
    return 'error' in parts ? undefined : parts
  }, [variant, picked, packs])
  const cell = { view: 'iso' as const, x: 0, y: 0, w: isoWorld, h: isoWorld, dims: false }
  const project = useMemo(() => (carcass ? isoProjector(carcass, packs, style.view, style.iso, cell) : undefined), [carcass, packs, style])
  const box = useMemo(() => {
    const own = (carcass ?? []).filter((p) => p.role === packs.kitchen.roles['carcass'])
    if (!own.length) return undefined
    return {
      min: [Math.min(...own.map((p) => p.x)), Math.min(...own.map((p) => p.y)), Math.min(...own.map((p) => p.z))] as Vec3,
      max: [Math.max(...own.map((p) => p.x + p.w)), Math.max(...own.map((p) => p.y + p.d)), Math.max(...own.map((p) => p.z + p.h))] as Vec3,
    }
  }, [carcass, packs]),
  /* sizes in the order of the axes: width (x), depth (y), height (z) */
  sizes = picked?.measures ? ([picked.measures.width, picked.measures.depth, picked.measures.height] as Vec3) : undefined
  const commit = ([w, d, h]: Vec3) => {
    const { raws, index: v, apply } = editing
    let next = raws
    if (w !== sizes?.[0]) next = edit.setWidth(next, v, selection.zone, selection.segment, w)
    if (h !== sizes?.[2]) next = edit.setMeasure(next, v, selection.zone, selection.segment, 'height', h)
    if (d !== sizes?.[1]) next = edit.setMeasure(next, v, selection.zone, selection.segment, 'depth', d)
    apply(next)
  }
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
    <Surface world={picture.world} fitKey={`${variant?.id}-${mode}-${picture.world.w}-${picture.world.h}`} poseKey={`carcass-${variant?.id}-${mode}-${selection.zone}-${selection.segment}`}
      onDouble={mode === 'iso' ? () => setHandles(!handles) : undefined}>
      {render(picture.items)}
      {handles && mode === 'iso' && box && project && sizes && <Handles box={box} project={project} sizes={sizes} snaps={snaps} look={style.view} onCommit={commit} />}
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
      {m?.plinth !== undefined && m.plinth > 0 && chip('plinth', m.plinth)}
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
  const own = variant?.heights ?? {}
  const value = (n: number | undefined) => <ValueText>{n === undefined ? t('draws.carcass.open') : `${n} mm`}</ValueText>
  /** A construction value of the variant: the typed one, else the pack's, else empty with "open". Emptying the field puts the pack's value back. */
  const typed = (key: edit.OwnKeyName, label: string, fallback: number | undefined) => (
    <MeasureField key={key} label={label} value={own[key] ?? fallback} field={key} open={t('draws.carcass.open')} onCommit={(n) => apply(edit.setOwn(raws, v, key, n))} />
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
            <MeasureField label={t('draws.field.width')} value={m.width} field="width" onCommit={(n) => n !== undefined && apply(edit.setWidth(raws, v, z, i, n))} />
            <MeasureField label={t('draws.field.height')} value={m.height} field="height" onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'height', n))} />
            <MeasureField label={t('draws.field.depth')} value={m.depth} field="depth" onCommit={(n) => apply(edit.setMeasure(raws, v, z, i, 'depth', n))} />
            {shelved && (
              <FieldRow label={t('draws.carcass.shelves')}>
                <Stepper value={shelvesFor(picked.cabinet, pack, variant?.heights.carcass)} min={0} max={Number.isFinite(limit) ? limit : undefined} label={t('draws.carcass.shelves')} unit={t('draws.carcass.shelves.unit')}
                  onChange={(n) => apply(edit.setShelves(raws, v, z, i, n, shelfFallback(variant!.zones[z], i, picked.cabinet, m.height, pack)))} />
              </FieldRow>
            )}
          </>
        ) : (
          <Hint>{t('draws.carcass.pick')}</Hint>
        )}
      </Fold>
      <Fold label={t('draws.carcass.construction')}>
        {typed('panel', t('draws.carcass.panel'), pack.panel)}
        {typed('back', t('draws.carcass.back'), pack.back)}
        {m?.plinth !== undefined && m.plinth > 0 && <FieldRow label={t('draws.carcass.plinth')}>{value(m.plinth)}</FieldRow>}
        {typed('grooveOffset', t('draws.carcass.groove'), construction.grooveOffset)}
        {typed('backAllowance', t('draws.carcass.allowance'), construction.backAllowance)}
        {typed('shelfPlay', t('draws.carcass.play'), construction.shelfPlay)}
        {typed('shelfSetback', t('draws.carcass.setback'), construction.shelfSetback)}
      </Fold>
    </>
  )
}
