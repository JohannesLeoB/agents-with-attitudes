import { useEffect, useMemo, useState } from 'react'
import { fileURL, listWorks, readWork, savePDF, shellName, type WorkEntry } from './bridge'
import { decodeVariant, type Part, type Sketch, type Variant } from './draws/model'
import { loadPacks } from './draws/setup'
import { packLibrary, kitchenSpec, parseSegments } from './draws/plan'
import { generate } from './draws/kitchen'
import { drawingScale, extent, frontView, rowSize, type SheetItem } from './draws/front'
import { Surface, type Box } from './Surface'

const packs = loadPacks()
const library = packLibrary(packs.kitchen)

interface Drawn { items: SheetItem[]; problems: string[]; scale?: number }

function drawPlan(variant: Variant): Drawn {
  const problems: string[] = []
  const zones = variant.zones.map((zone, index) => {
    try {
      const spec = kitchenSpec(zone, library, packs.kitchen, 'z' + index)
      return spec ? generate(spec, packs.kitchen).parts : undefined
    } catch (error) {
      problems.push(`Zeile ${index + 1} lässt sich nicht zeichnen (${(error as Error).message})`)
      return undefined
    }
  }).filter((parts): parts is Part[] => !!parts && parts.length > 0)
  if (!zones.length) return { items: [], problems }
  const size = rowSize(packs, variant.zones.filter((zone) => parseSegments(zone.segments).length).length)
  const scale = drawingScale(zones.map(extent), packs, size)
  if (!scale) return { items: [], problems: [...problems, 'kein Maßstab'] }
  const s = packs.sheet
  const items = zones.flatMap((parts, row) =>
    frontView(parts, packs, { x: s.margin + s.gap, y: s.margin + s.gap + row * (size.height + s.gap * 2),
      w: size.width * packs.frontCell.width, h: size.height * packs.frontCell.height }, scale))
  return { items, problems, scale }
}

function SheetItems({ items }: { items: SheetItem[] }) {
  return (
    <>
      {items.map((item, i) => {
        switch (item.t) {
          case 'rect': return <rect key={i} x={item.x} y={item.y} width={item.w} height={item.h} fill={item.fill ?? 'none'} />
          case 'line': return <line key={i} x1={item.x1} y1={item.y1} x2={item.x2} y2={item.y2} stroke={item.color} strokeWidth={item.width} strokeLinecap="square" />
          case 'text': return (
            <text key={i} x={item.x} y={item.y} fontSize={item.size} textAnchor={item.anchor} fontWeight={item.weight} fill={item.color}
              transform={item.rotation ? `rotate(${item.rotation} ${item.x} ${item.y})` : undefined}>{item.text}</text>
          )
        }
      })}
    </>
  )
}

function Paper({ items }: { items: SheetItem[] }) {
  const s = packs.sheet
  return (
    <>
      <rect x={0} y={0} width={s.width} height={s.height} fill={packs.ci.paper} className="paper" />
      <SheetItems items={items} />
    </>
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
  const points = [
    ...sketch.strokes.flatMap((s) => [s.from, s.to]),
    ...sketch.marks.map((m) => m.at),
    ...sketch.inks.flatMap((ink) => ink.points),
  ]
  const bounds: Box = useMemo(() => {
    const xs = points.map((p) => p.x), ys = points.map((p) => p.y)
    if (image && image.w > 0 && scale) { xs.push(0, image.w * scale); ys.push(0, image.h * scale) }
    if (!xs.length) return { x: 0, y: 0, w: 1000, h: 1000 }
    const x = Math.min(...xs), y = Math.min(...ys)
    return { x, y, w: Math.max(Math.max(...xs) - x, 1), h: Math.max(Math.max(...ys) - y, 1) }
  }, [JSON.stringify(points), image?.w, scale])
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

export function App() {
  const [works, setWorks] = useState<WorkEntry[]>([])
  const [work, setWork] = useState<string>()
  const [variants, setVariants] = useState<Variant[]>([])
  const [letter, setLetter] = useState<string>()
  const [view, setView] = useState<'plan' | 'sketch'>(location.hash === '#sketch' ? 'sketch' : 'plan')
  const [note, setNote] = useState('')

  useEffect(() => {
    listWorks().then((found) => { setWorks(found); setWork(found[0]?.name) }).catch((e) => setNote(String(e)))
  }, [])
  useEffect(() => {
    if (!work) return
    readWork(work).then((raw) => {
      const list = (Array.isArray(raw) ? raw : []).map(decodeVariant)
      setVariants(list)
      setLetter(list[0]?.letter)
    }).catch((e) => setNote(String(e)))
  }, [work])

  const variant = variants.find((v) => v.letter === letter)
  const drawn = useMemo(() => (variant ? drawPlan(variant) : { items: [], problems: [] }), [variant])
  const sheet: Box = { x: 0, y: 0, w: packs.sheet.width, h: packs.sheet.height }
  useEffect(() => {
    if (drawn.items.length) setTimeout(() => { document.title = 'drawn' }, 0)
  }, [drawn])

  return (
    <div className="app">
      <header className="bar">
        <select value={work ?? ''} onChange={(e) => setWork(e.target.value)}>
          {works.map((w) => <option key={w.name} value={w.name}>{w.name}</option>)}
        </select>
        <div className="segmented">
          {variants.map((v) => (
            <button key={v.id} className={v.letter === letter ? 'on' : ''} onClick={() => setLetter(v.letter)}>{v.letter}</button>
          ))}
        </div>
        <div className="segmented">
          <button className={view === 'plan' ? 'on' : ''} onClick={() => setView('plan')}>Plan</button>
          <button className={view === 'sketch' ? 'on' : ''} onClick={() => setView('sketch')}>Skizze</button>
        </div>
        <span className="grow" />
        <span className="quiet">{shellName()}{drawn.scale ? ` · 1:${drawn.scale}` : ''}</span>
        <button onClick={async () => setNote(await savePDF(`${work ?? 'Plan'} ${letter ?? ''}`.trim()))}>PDF</button>
      </header>
      {note || drawn.problems.length ? <div className="note">{[note, ...drawn.problems].filter(Boolean).join(' · ')}</div> : null}
      <main className="stage">
        {view === 'plan'
          ? <Surface world={sheet} fitKey={`${work}-${letter}-plan`}><Paper items={drawn.items} /></Surface>
          : variant ? <SketchLayer key={`${work}-${letter}`} sketch={variant.sketch} /> : null}
      </main>
      <svg className="print" viewBox={`0 0 ${packs.sheet.width} ${packs.sheet.height}`} width={`${packs.sheet.width}mm`} height={`${packs.sheet.height}mm`}>
        <SheetItems items={drawn.items} />
      </svg>
    </div>
  )
}
