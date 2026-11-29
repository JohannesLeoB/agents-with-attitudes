// The sketch editor's three lanes: tools on the left, the sheet in the middle, colours, perspective and paper on the right.
import { useEffect, useMemo, useRef, useState, type ReactNode } from 'react'
import raw from '@resources/draws_sketch.json'
import { ChoiceButton, Scroll, SegmentedControl, Slider, TextButton } from '../../../chrome/controls'
import { FieldRow, Fold, Hint, LaneRow } from '../../../chrome/lane'
import { SwatchGrid } from '../../../chrome/swatches'
import type { IconName } from '../../../chrome/icons'
import { locale, t, tn } from '../../../shell/texts'
import { tools, type SketchEngine, type Tool, type ToolId } from './engine'
import { solveBearings, startPoints, thirdPoint, type GuideMode, type Guides } from './perspective'
import { SketchCanvas, type PenInfo } from './SketchCanvas'

interface MarkerColor { code: string; hex: string; family: string }
interface SketchData {
  markers: { name: string; families: string[]; colors: MarkerColor[] }
  start: { color: string; format: string; landscape: boolean; paper: string }
  papers: { id: string; color: string }[]
  formats: { id: string; width: number; height: number }[]
  pixelsPerMillimetre: number
}
const data = raw as SketchData
const ppm = data.pixelsPerMillimetre
const decimal = new Intl.NumberFormat(locale, { maximumFractionDigits: 2 })
const glyphs: Record<ToolId, IconName> = {
  marker: 'marker', fineliner: 'pen', ink: 'drop', pencil: 'pencil', watercolor: 'brush', smudge: 'smudge', eraser: 'eraser', bearing: 'bearing',
}
const formatName = (id: string) => (id === 'square' ? t('draws.sketch.format.square') : id)

export interface SketchLanes { leading: ReactNode; center: ReactNode; trailing: ReactNode; detail: string }

export function useSketch(active: boolean): SketchLanes {
  const [toolId, setToolId] = useState<ToolId>('marker')
  const [settings, setSettings] = useState<Record<string, Tool>>(() => Object.fromEntries(tools.map((x) => [x.id, x])))
  const [color, setColor] = useState(data.start.color)
  const [recent, setRecent] = useState<string[]>([])
  const [family, setFamily] = useState('all')
  const [format, setFormat] = useState(data.start.format)
  const [landscape, setLandscape] = useState(data.start.landscape)
  const [paper, setPaper] = useState(data.start.paper)
  const [sheet, setSheet] = useState({ format: data.start.format, landscape: data.start.landscape, key: 0 })
  const [asking, setAsking] = useState(false)
  const [note, setNote] = useState('')
  const [pen, setPen] = useState<PenInfo>()
  const [open, setOpen] = useState({ colors: true, perspective: true, paper: false })
  const engine = useRef<SketchEngine | null>(null)
  const [, setTick] = useState(0)

  const dims = useMemo(() => {
    const f = data.formats.find((x) => x.id === sheet.format) ?? data.formats[0]
    const long = Math.max(f.width, f.height), short = Math.min(f.width, f.height)
    return sheet.landscape ? { w: long * ppm, h: short * ppm } : { w: short * ppm, h: long * ppm }
  }, [sheet])
  const [guides, setGuides] = useState<Guides>(() => ({
    mode: '2', points: startPoints('2', dims.w, dims.h), visible: true, magnetic: true, locked: false, density: 36, strength: 0.35,
    color: '#2f6fd6', bearings: [], pending: null,
  }))
  useEffect(() => { setGuides((g) => ({ ...g, points: startPoints(g.mode, dims.w, dims.h, g.mode === 'n' ? g.points : []), bearings: [], pending: null })) }, [dims, sheet.key])
  useEffect(() => { if (engine.current) engine.current.onChange = () => setTick((n) => n + 1) })

  const tool = settings[toolId]
  const marker = data.markers.colors.find((c) => c.code === color) ?? data.markers.colors[0]
  const setTool = (patch: Partial<Tool>) => setSettings((s) => ({ ...s, [toolId]: { ...s[toolId], ...patch } }))
  const pick = (code: string) => {
    setColor(code); setRecent((r) => [code, ...r.filter((x) => x !== code)].slice(0, 12))
    if (toolId === 'bearing' || toolId === 'eraser' || toolId === 'smudge') setToolId('marker')
  }
  const mode = (m: GuideMode) => setGuides({ ...guides, mode: m, points: startPoints(m, dims.w, dims.h, guides.points) })
  const swatches = (codes: MarkerColor[]) => codes.map((c) => ({ id: c.code, hex: c.hex, label: `${data.markers.name} ${c.code}` }))
  const shown = data.markers.colors.filter((c) => family === 'all' || c.family === family)

  const leading = (
    <Scroll>
      <div className="lane-list">
        {tools.map((x) => (
          <LaneRow key={x.id} glyph={glyphs[x.id]} label={t('draws.sketch.tool.' + x.id)} selected={x.id === toolId} onClick={() => setToolId(x.id)}
            trailing={<span className="text-caption tone-tertiary">{x.key.toUpperCase()}</span>} />
        ))}
      </div>
      {tool.kind !== 'bearing' ? (
        <>
          <FieldRow label={t('draws.sketch.size')}>
            <Slider label={t('draws.sketch.size')} value={tool.size} min={0.5} max={120} step={0.5} onChange={(size) => setTool({ size })}
              format={(v) => decimal.format(v / ppm) + ' mm'} />
          </FieldRow>
          <FieldRow label={t('draws.sketch.opacity')}>
            <Slider label={t('draws.sketch.opacity')} value={tool.opacity} min={0.05} max={1} step={0.01} onChange={(opacity) => setTool({ opacity })}
              format={(v) => Math.round(v * 100) + ' %'} />
          </FieldRow>
          <FieldRow label={t('draws.sketch.flow')} last>
            <Slider label={t('draws.sketch.flow')} value={tool.flow} min={0.02} max={1} step={0.01} onChange={(flow) => setTool({ flow })}
              format={(v) => Math.round(v * 100) + ' %'} />
          </FieldRow>
        </>
      ) : <Hint>{t('draws.sketch.bearing.hint')}</Hint>}
      <div className="field-row last">
        <span className="sketch-color grow">
          <span className="sketch-dot" style={{ background: marker.hex }} />
          <span className="text-bodyEmphasis">{marker.code}</span>
        </span>
      </div>
      {recent.length ? <SwatchGrid small swatches={swatches(recent.map((code) => data.markers.colors.find((c) => c.code === code)!))} selected={color} onPick={pick} /> : null}
      <Hint><span className="text-caption tone-tertiary">{t('draws.sketch.keys')}</span></Hint>
    </Scroll>
  )

  const center = (
    <div className="canvas-well">
      <SketchCanvas width={dims.w} height={dims.h} paper={data.papers.find((p) => p.id === paper)?.color ?? '#ffffff'} tool={tool} color={marker.hex}
        guides={guides} onGuides={setGuides} engine={engine} sheetKey={sheet.key} active={active} onPen={setPen}
        onTool={setToolId} onSize={(k) => setTool({ size: Math.max(0.5, Math.min(120, tool.size * k)) })} onOpacity={(opacity) => setTool({ opacity })} />
    </div>
  )

  const solve = () => {
    const r = solveBearings(guides.bearings)
    if (!r) { setNote(t('draws.sketch.bearing.parallel')); return }
    const points = [...guides.points, r.point]
    setGuides({ ...guides, mode: 'n', points, bearings: [], pending: null, visible: true })
    setNote(t('draws.sketch.bearing.done', points.length, decimal.format(r.rms / ppm)))
  }
  const third = () => {
    if (guides.points.length < 2) return
    const r = thirdPoint(guides.points[0], guides.points[1], { x: dims.w / 2, y: dims.h / 2 })
    if (!r) { setNote(t('draws.sketch.third.none')); return }
    setGuides({ ...guides, mode: '3', points: [guides.points[0], guides.points[1], r.point] })
    setNote(t('draws.sketch.third.done', Math.round(r.focal / ppm)))
  }
  const toggle = (key: 'visible' | 'magnetic' | 'locked') => setGuides({ ...guides, [key]: !guides[key] })

  const trailing = (
    <Scroll>
      {note ? <Hint>{note}</Hint> : null}
      <Fold label={t('draws.sketch.colors')} value={data.markers.colors.length} open={open.colors} onToggle={() => setOpen({ ...open, colors: !open.colors })}>
        <FieldRow label={t('draws.sketch.family')} last>
          <ChoiceButton value={family} onChange={setFamily}
            choices={[{ id: 'all', label: t('draws.sketch.family.all') }, ...data.markers.families.map((f) => ({ id: f, label: f }))]} />
        </FieldRow>
        <SwatchGrid swatches={swatches(shown)} selected={color} onPick={pick} />
      </Fold>
      <Fold label={t('draws.sketch.perspective')} open={open.perspective} onToggle={() => setOpen({ ...open, perspective: !open.perspective })}>
        <FieldRow label={t('draws.sketch.points')}>
          <SegmentedControl value={guides.mode} onChange={mode}
            choices={[{ id: '1', label: '1' }, { id: '2', label: '2' }, { id: '3', label: '3' }, { id: 'n', label: t('draws.sketch.points.more') }]} />
        </FieldRow>
        {(['visible', 'magnetic', 'locked'] as const).map((key) => (
          <FieldRow key={key} label={t('draws.sketch.' + key)}>
            <SegmentedControl value={guides[key] ? 'on' : 'off'} onChange={() => toggle(key)}
              choices={[{ id: 'off', label: t('draws.sketch.off') }, { id: 'on', label: t('draws.sketch.on') }]} />
          </FieldRow>
        ))}
        <FieldRow label={t('draws.sketch.density')}>
          <Slider label={t('draws.sketch.density')} value={guides.density} min={6} max={90} step={1} onChange={(density) => setGuides({ ...guides, density })} format={(v) => String(v)} />
        </FieldRow>
        <FieldRow label={t('draws.sketch.strength')}>
          <Slider label={t('draws.sketch.strength')} value={guides.strength} min={0.05} max={1} step={0.01} onChange={(strength) => setGuides({ ...guides, strength })}
            format={(v) => Math.round(v * 100) + ' %'} />
        </FieldRow>
        <FieldRow label={t('draws.sketch.guideColor')} last>
          <input className="sketch-color-input" type="color" aria-label={t('draws.sketch.guideColor')} value={guides.color}
            onChange={(e) => setGuides({ ...guides, color: e.target.value })} />
        </FieldRow>
        <div className="button-row">
          <TextButton label={t('draws.sketch.addPoint')} glyph="plus" onClick={() => setGuides({ ...guides, mode: 'n', points: [...guides.points, { x: dims.w / 2, y: dims.h * 0.42 }] })} />
          <TextButton label={t('draws.sketch.bearing.set')} glyph="bearing" disabled={guides.bearings.length < 2} onClick={solve} />
          <TextButton label={t('draws.sketch.bearing.clear')} glyph="close" disabled={!guides.bearings.length && !guides.pending}
            onClick={() => setGuides({ ...guides, bearings: [], pending: null })} />
          <TextButton label={t('draws.sketch.third')} glyph="plus" disabled={guides.points.length < 2} onClick={third} />
        </div>
        <Hint><span className="text-caption tone-tertiary">{tn('draws.sketch.bearing.count', guides.bearings.length)}</span></Hint>
      </Fold>
      <Fold label={t('draws.sketch.paper')} open={open.paper} onToggle={() => setOpen({ ...open, paper: !open.paper })}>
        <FieldRow label={t('draws.sketch.format')}>
          <ChoiceButton value={format} onChange={setFormat} choices={data.formats.map((f) => ({ id: f.id, label: formatName(f.id) }))} />
        </FieldRow>
        <FieldRow label={t('draws.sketch.orientation')}>
          <SegmentedControl value={landscape ? 'l' : 'p'} onChange={(v) => setLandscape(v === 'l')}
            choices={[{ id: 'l', label: t('draws.sketch.landscape') }, { id: 'p', label: t('draws.sketch.portrait') }]} />
        </FieldRow>
        <FieldRow label={t('draws.sketch.paper')} last>
          <ChoiceButton value={paper} onChange={setPaper} choices={data.papers.map((p) => ({ id: p.id, label: t('draws.sketch.paper.' + p.id) }))} />
        </FieldRow>
        <div className="button-row">
          {asking ? (
            <>
              <span className="text-body tone-secondary">{t('draws.sketch.newSheet.ask')}</span>
              <TextButton label={t('draws.sketch.newSheet.yes')} onClick={() => { setSheet({ format, landscape, key: sheet.key + 1 }); setAsking(false) }} />
              <TextButton label={t('draws.sketch.cancel')} onClick={() => setAsking(false)} />
            </>
          ) : <TextButton label={t('draws.sketch.newSheet')} glyph="doc" onClick={() => setAsking(true)} />}
        </div>
      </Fold>
      <div className="button-row">
        <TextButton label={t('draws.sketch.undo')} glyph="retry" disabled={!engine.current?.canUndo} onClick={() => engine.current?.undo()} />
        <TextButton label={t('draws.sketch.redo')} glyph="next" disabled={!engine.current?.canRedo} onClick={() => engine.current?.redo()} />
      </div>
    </Scroll>
  )

  const penText = pen ? t('draws.sketch.pen', pen.type, pen.pressure.toFixed(2), pen.tiltX, pen.tiltY) : ''
  const detail = [`${formatName(sheet.format)} ${t(sheet.landscape ? 'draws.sketch.landscape' : 'draws.sketch.portrait')}`, t('draws.sketch.tool.' + toolId), marker.code, penText]
    .filter(Boolean).join(' · ')
  return { leading, center, trailing, detail }
}
