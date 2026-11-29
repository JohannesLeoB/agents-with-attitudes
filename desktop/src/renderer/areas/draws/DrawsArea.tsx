// Draws on the frame: the editor deck and its list on the left, the sheet in the middle, the variant on the right.
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { CardDeck, ChoiceButton, Scroll, SegmentedControl, TextButton, type DeckEntry } from '../../chrome/controls'
import { FieldRow, Fold, Hint, LaneRow } from '../../chrome/lane'
import { Surface, type Box } from '../../chrome/Surface'
import type { AreaLanes } from '../../shell/Frame'
import { fileURL, listWorks, readWork, savePDF, saveWork, signalReady, type WorkEntry } from '../../shell/bridge'
import { locale, t, tn } from '../../shell/texts'
import raw from '@resources/draws_setup.json'
import type { SheetItem } from './composer'
import { ConfiguratorCanvas, SegmentPanel, type Editing, type Selection } from './configure'
import { insertCabinet, setStage, type RawVariant } from './edits'
import { cabinetGroups, decodeVariant, type LibraryCabinet, type Sketch } from './model'
import { packLibrary, parseSegments } from './plan'
import { loadPacks } from './setup'
import { defaultStyle, planSheet } from './sheet'
import { useSketch } from './sketch/useSketch'

const packs = loadPacks()
const library = packLibrary(packs.kitchen)
const number = new Intl.NumberFormat(locale)
const style = defaultStyle(packs, (raw as { look: { azimuth: number; tilt: number } }).look)
const layoutIDs = packs.layouts.map((layout) => layout.id)

type Editor = 'configurator' | 'plan' | 'draw' | 'sketch' | 'files'
const editors: { id: Editor; glyph: DeckEntry['glyph'] }[] = [
  { id: 'configurator', glyph: 'configurator' },
  { id: 'plan', glyph: 'plan' },
  { id: 'draw', glyph: 'sketch' },
  { id: 'sketch', glyph: 'marker' },
  { id: 'files', glyph: 'folder' },
]
const deckEntry = (id: Editor): DeckEntry => ({
  id, glyph: editors.find((e) => e.id === id)!.glyph, name: t('draws.editor.' + id), help: t('draws.editor.sub.' + id),
})

function SheetItems({ items }: { items: SheetItem[] }) {
  return (
    <g className="sheet-items">
      {items.map((item, i) => {
        switch (item.t) {
          case 'rect': return <rect key={i} x={item.x} y={item.y} width={item.w} height={item.h} fill={item.fill ?? 'none'} stroke={item.stroke} strokeWidth={item.width} />
          case 'line': return <line key={i} x1={item.x1} y1={item.y1} x2={item.x2} y2={item.y2} stroke={item.color} strokeWidth={item.width} strokeLinecap="square" />
          case 'polygon': return (
            <polygon key={i} points={item.points.map((p) => p.join(',')).join(' ')} fill={item.fill ?? 'none'} stroke={item.stroke}
              strokeWidth={item.stroke ? item.width : undefined} strokeLinejoin="round" />
          )
          case 'text': return (
            <text key={i} x={item.x} y={item.y} fontSize={item.size} textAnchor={item.anchor} fontWeight={item.weight} fill={item.color}
              letterSpacing={item.tracking} dominantBaseline={item.baseline === 'top' ? 'text-before-edge' : undefined}
              transform={item.rotation ? `rotate(${item.rotation} ${item.x} ${item.y})` : undefined}>{item.text}</text>
          )
        }
      })}
    </g>
  )
}

function useImageSize(url: string | undefined) {
  const [size, setSize] = useState<{ w: number; h: number } | null>(null)
  useEffect(() => {
    setSize(null)
    if (!url) return
    const image = new Image()
    image.onload = () => setSize({ w: image.naturalWidth, h: image.naturalHeight })
    image.onerror = () => setSize({ w: 0, h: 0 })
    image.src = url
  }, [url])
  return size
}

function SketchLayer({ sketch }: { sketch: Sketch }) {
  const url = sketch.underlay?.path ? fileURL(sketch.underlay.path) : undefined
  const image = useImageSize(url)
  const scale = sketch.underlay?.scale
  const points = [...sketch.strokes.flatMap((s) => [s.from, s.to]), ...sketch.marks.map((m) => m.at), ...sketch.inks.flatMap((ink) => ink.points)]
  const key = JSON.stringify(points)
  const bounds: Box = useMemo(() => {
    const xs = points.map((p) => p.x), ys = points.map((p) => p.y)
    if (image && image.w > 0 && scale) { xs.push(0, image.w * scale); ys.push(0, image.h * scale) }
    if (!xs.length) return { x: 0, y: 0, w: 1000, h: 1000 }
    const x = Math.min(...xs), y = Math.min(...ys)
    return { x, y, w: Math.max(Math.max(...xs) - x, 1), h: Math.max(Math.max(...ys) - y, 1) }
  }, [key, image?.w, scale])
  const line = Math.max(bounds.w, bounds.h) / 600
  return (
    <Surface world={bounds} fitKey={JSON.stringify(bounds)}>
      {image && image.w > 0 && scale && url ? <image href={url} x={0} y={0} width={image.w * scale} height={image.h * scale} opacity={0.55} /> : null}
      {sketch.strokes.map((s) => (
        <line key={s.id} x1={s.from.x} y1={s.from.y} x2={s.to.x} y2={s.to.y} stroke="var(--color-ink)" strokeWidth={line}
          strokeDasharray={s.certainty === 'measured' ? undefined : `${line * 4} ${line * 3}`} strokeLinecap="round" />
      ))}
      {sketch.inks.map((ink, i) => (
        <polyline key={i} points={ink.points.map((p) => `${p.x},${p.y}`).join(' ')} fill="none" stroke="var(--color-signal)" strokeWidth={line} />
      ))}
      {sketch.marks.map((m) => (
        <g key={m.id}>
          <circle cx={m.at.x} cy={m.at.y} r={line * 6} fill="var(--color-sheet)" stroke="var(--color-ink)" strokeWidth={line} />
          <text x={m.at.x} y={m.at.y + line * 2.5} fontSize={line * 7} textAnchor="middle" fill="var(--color-ink)">{m.symbol.slice(0, 2)}</text>
        </g>
      ))}
    </Surface>
  )
}

function Library({ onPlace }: { onPlace: (cabinet: LibraryCabinet) => void }) {
  const [open, setOpen] = useState<Record<string, boolean>>({ base: true })
  const groups = cabinetGroups.map((kind) => ({ kind, items: library.filter((cabinet) => cabinet.group === kind) })).filter((g) => g.items.length)
  return (
    <Scroll>
      {groups.map(({ kind, items }) => (
        <Fold key={kind} label={t('draws.group.' + kind)} value={items.length} open={!!open[kind]} onToggle={() => setOpen({ ...open, [kind]: !open[kind] })}>
          <div className="lane-list">
            {items.map((cabinet) => (
              <LaneRow key={cabinet.id} letters={cabinet.code.slice(0, 2).toUpperCase()} label={cabinet.name} onClick={() => onPlace(cabinet)}
                trailing={cabinet.width ? <span className="text-caption tone-tertiary">{number.format(cabinet.width)} mm</span> : null} />
            ))}
          </div>
        </Fold>
      ))}
    </Scroll>
  )
}

const dateFormat = new Intl.DateTimeFormat(locale, { dateStyle: 'medium', timeStyle: 'short' })

const stages = ['planning', 'proof', 'final']
const widths: number[] = ((raw as { widths?: number[] }).widths ?? []).filter((w) => w > 0)
const saveDelay = 400

export function useDraws(): AreaLanes {
  const [works, setWorks] = useState<WorkEntry[]>([])
  const [work, setWork] = useState<string>()
  const [raws, setRaws] = useState<RawVariant[]>([])
  const [, setHistory] = useState<{ past: RawVariant[][]; future: RawVariant[][] }>({ past: [], future: [] })
  const [letter, setLetter] = useState<string>()
  const [editor, setEditor] = useState<Editor>(() => (editors.find((e) => e.id === location.hash.split('/')[1])?.id ?? 'plan'))
  const [selection, setSelection] = useState<Selection>({ zone: 0, segment: 0 })
  const [folds, setFolds] = useState({ variants: true, sheet: true, checkout: true })
  const [layout, setLayout] = useState(layoutIDs[0])
  const [note, setNote] = useState('')
  const saving = useRef<{ timer?: ReturnType<typeof setTimeout>; work?: string; data?: RawVariant[] }>({})

  const flush = useCallback(() => {
    const pending = saving.current
    if (pending.timer) clearTimeout(pending.timer)
    if (pending.work && pending.data) saveWork(pending.work, pending.data).catch((e) => setNote(String(e)))
    saving.current = {}
  }, [])
  useEffect(() => () => flush(), [flush])

  useEffect(() => {
    listWorks().then((found) => { setWorks(found); setWork(found[0]?.name) }).catch((e) => setNote(String(e)))
  }, [])
  useEffect(() => {
    if (!work) return
    flush()
    readWork(work).then((loaded) => {
      const list = Array.isArray(loaded) ? (loaded as RawVariant[]) : []
      setRaws(list)
      setHistory({ past: [], future: [] })
      setLetter(list[0]?.letter)
      setSelection({ zone: 0, segment: 0 })
    }).catch((e) => setNote(String(e)))
  }, [work, flush])

  const store = useCallback((next: RawVariant[]) => {
    setRaws(next)
    if (!work) return
    if (saving.current.timer) clearTimeout(saving.current.timer)
    saving.current = { work, data: next, timer: setTimeout(flush, saveDelay) }
  }, [work, flush])

  const apply = useCallback((next: RawVariant[], chosen?: Selection) => {
    if (next === raws) return
    setHistory((h) => ({ past: [...h.past, raws], future: [] }))
    store(next)
    if (chosen) setSelection(chosen)
  }, [raws, store])

  useEffect(() => {
    const key = (event: KeyboardEvent) => {
      if (editor === 'sketch') return                       // the sketch sheet keeps its own history
      if (!(event.metaKey && event.key.toLowerCase() === 'z')) return
      if ((event.target as HTMLElement)?.closest('input, textarea')) return
      event.preventDefault()
      setHistory((h) => {
        if (event.shiftKey) {
          const next = h.future[h.future.length - 1]
          if (!next) return h
          store(next)
          return { past: [...h.past, raws], future: h.future.slice(0, -1) }
        }
        const previous = h.past[h.past.length - 1]
        if (!previous) return h
        store(previous)
        return { past: h.past.slice(0, -1), future: [...h.future, raws] }
      })
    }
    window.addEventListener('keydown', key)
    return () => window.removeEventListener('keydown', key)
  }, [raws, store, editor])

  const variants = useMemo(() => raws.map(decodeVariant), [raws])
  const vIndex = Math.max(0, variants.findIndex((v) => v.letter === letter))
  const variant = variants[vIndex]
  const editing: Editing = { raws, index: vIndex, apply }
  const place = (cabinet: LibraryCabinet) => {
    if (!variant) return
    const zone = variant.zones[selection.zone] ? selection.zone : 0
    const count = parseSegments(variant.zones[zone]?.segments ?? '').length
    const at = count ? Math.min(selection.segment + 1, count) : 0
    const r = insertCabinet(raws, vIndex, zone, at, cabinet.width ?? widths[0] ?? 600, cabinet.id.startsWith('pack/') && !cabinet.appliance ? undefined : cabinet,
      cabinet.id.startsWith('pack/') && !cabinet.appliance && cabinet.kind !== 'base' ? cabinet.kind : undefined)
    apply(r.variants, { zone, segment: r.selected ?? at })
  }
  const drawn = useMemo(() => (variant
    ? planSheet(variant, packs, library, { layout, style, dimensions: true, date: new Date() })
    : { items: [], problems: [], scale: undefined }), [variant, layout])
  useEffect(() => {
    if (drawn.items.length) setTimeout(signalReady, 0)
  }, [drawn])
  const sheet: Box = { x: 0, y: 0, w: packs.sheet.width, h: packs.sheet.height }
  const segments = variant ? variant.zones.flatMap((zone) => parseSegments(zone.segments)) : []
  const total = segments.reduce((sum, s) => sum + s.width, 0)
  const rows = variant ? variant.zones.length : 0
  const meta = variant ? tn('draws.variant.meta', segments.length, number.format(total)) + (rows > 1 ? ' · ' + tn('draws.variant.rows', rows) : '') : undefined

  const leadingBody = editor === 'files' ? (
    <Scroll>
      <div className="lane-list">
        {works.map((w) => (
          <LaneRow key={w.name} glyph="doc" label={w.name} selected={w.name === work} onClick={() => setWork(w.name)} />
        ))}
      </div>
    </Scroll>
  ) : editor === 'draw' ? <Scroll /> : <Library onPlace={place} />

  const centerBody = editor === 'draw'
    ? variant ? <SketchLayer key={`${work}-${letter}`} sketch={variant.sketch} /> : null
    : editor === 'configurator'
      ? variant ? <ConfiguratorCanvas variant={variant} packs={packs} library={library} style={style} selection={selection} onSelect={setSelection}
          render={(items) => <SheetItems items={items} />} /> : null
      : <Surface world={sheet} fitKey={`${work}-${letter}-plan`}>
          <SheetItems items={drawn.items} />
          <rect x={0} y={0} width={sheet.w} height={sheet.h} className="paper-edge" />
        </Surface>
  const shownEditor = editor === 'files' ? 'plan' : editor
  const sketch = useSketch(editor === 'sketch')
  if (editor === 'sketch') {
    return {
      leading: { title: t('draws.lane.sketch'), body: <>{sketch.leading}<CardDeck current={deckEntry(editor)} entries={editors.map((e) => deckEntry(e.id))}
        onPick={(id) => setEditor(id as Editor)} help={(open) => t(open ? 'draws.deck.hide' : 'draws.deck.show')} /></> },
      center: { title: t('draws.editor.sketch'), detail: sketch.detail, body: sketch.center },
      trailing: { title: t('draws.sketch.colors'), body: sketch.trailing },
    }
  }

  return {
    leading: {
      title: t('draws.lane.' + editor),
      body: (
        <>
          {leadingBody}
          <CardDeck current={deckEntry(editor)} entries={editors.map((e) => deckEntry(e.id))} onPick={(id) => setEditor(id as Editor)}
            help={(open) => t(open ? 'draws.deck.hide' : 'draws.deck.show')} />
        </>
      ),
    },
    center: {
      title: t('draws.editor.' + shownEditor),
      detail: t('draws.editor.sub.' + shownEditor),
      body: (
        <div className="canvas-well">
          {centerBody}
          <svg className="print" viewBox={`0 0 ${sheet.w} ${sheet.h}`} width={`${sheet.w}mm`} height={`${sheet.h}mm`}>
            <SheetItems items={drawn.items} />
          </svg>
        </div>
      ),
    },
    trailing: {
      title: variant ? t('draws.variant.name', variant.letter) : t('area.draws.lane.trailing'),
      detail: meta,
      body: (
        <Scroll>
          {note || drawn.problems.length ? <Hint>{[note, ...drawn.problems].filter(Boolean).join(' · ')}</Hint> : null}
          {variants.length > 1 ? (
            <Fold label={t('draws.variants')} value={variants.length} open={folds.variants} onToggle={() => setFolds({ ...folds, variants: !folds.variants })}>
              <FieldRow label={t('draws.variants')} last>
                <SegmentedControl value={letter ?? ''} choices={variants.map((v) => ({ id: v.letter, label: v.letter }))}
                  onChange={(id) => { setLetter(id); setSelection({ zone: 0, segment: 0 }) }} />
              </FieldRow>
            </Fold>
          ) : null}
          {variant && (editor === 'configurator' || editor === 'plan') ? (
            <SegmentPanel variant={variant} packs={packs} library={library} selection={selection} onSelect={setSelection} editing={editing} widths={widths} />
          ) : null}
          {editor === 'plan' ? (
            <Fold label={t('draws.view')} open={folds.sheet} onToggle={() => setFolds({ ...folds, sheet: !folds.sheet })}>
              <FieldRow label={t('draws.layout.choose')}>
                <ChoiceButton value={layout} onChange={setLayout} choices={layoutIDs.map((id) => ({ id, label: t('draws.layout.' + id) }))} />
              </FieldRow>
              <FieldRow label={t('draws.plan.format')}><span className="text-body">{packs.sheet.format ?? '–'}</span></FieldRow>
              <FieldRow label={t('draws.plan.scaleLabel')} last><span className="text-body">{drawn.scale ? `1:${drawn.scale}` : '–'}</span></FieldRow>
            </Fold>
          ) : null}
          <Fold label={t('draws.compile')} open={folds.checkout} onToggle={() => setFolds({ ...folds, checkout: !folds.checkout })}>
            {variant ? (
              <FieldRow label={t('draws.stage')}>
                <SegmentedControl value={variant.stage} choices={stages.map((id) => ({ id, label: t('draws.stage.' + id) }))}
                  onChange={(stage) => apply(setStage(raws, vIndex, stage))} />
              </FieldRow>
            ) : null}
            <FieldRow label={t('draws.compile.offer.pdf')} last>
              <TextButton label={t('draws.compile.pdf')} glyph="export" disabled={!drawn.items.length}
                onClick={async () => { flush(); setNote(await savePDF(`${work ?? 'Plan'} ${letter ?? ''}`.trim())) }} />
            </FieldRow>
          </Fold>
          {work ? <Hint><span className="text-caption tone-tertiary">{work} · {dateFormat.format(works.find((w) => w.name === work)?.modified ?? 0)}</span></Hint> : null}
        </Scroll>
      ),
    },
  }
}
