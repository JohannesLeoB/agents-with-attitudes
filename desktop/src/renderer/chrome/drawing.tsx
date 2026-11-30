// What drawings are made of: the stage a sketch is painted on and its overlays, the layers of a plan sheet and of a stored sketch,
// the rows that go with a sketch, and the pages of a moodboard with their paper.
import { type ComponentProps, type PointerEvent, type ReactNode } from 'react'
import { cx } from './basics'
import type { Box } from './surface'
import './drawing.css'

type Point = { x: number; y: number }
const keep = (event: PointerEvent) => event.stopPropagation()

// --- Overlays of a sketch stage (the stage itself is CanvasStage in surface)

/** A round handle over a stage, centred on a point of it. */
export const StageHandle = ({ x, y }: { x: number; y: number }) => <i className="stage-handle" style={{ left: x, top: y }} />

/** The lower left corner of a stage, for a panel of glass. A press on it does not reach the stage. */
export const StageCorner = ({ children }: { children: ReactNode }) => (
  <div className="stage-corner" onPointerDown={keep}>
    {children}
  </div>
)

/** The bottom middle of a stage, for its tools. A press on it does not reach the stage. */
export const StageTray = ({ children }: { children: ReactNode }) => (
  <div className="stage-tray" onPointerDown={keep}>
    {children}
  </div>
)

/** The top middle of a stage, for a panel of glass that asks one thing (a length). A press on it does not reach the stage. */
export const StageNotice = ({ children }: { children: ReactNode }) => (
  <div className="stage-notice" onPointerDown={keep}>
    {children}
  </div>
)

// --- Layers of the SVG worlds

/** The items of a plan sheet; text in them is set in the text face. */
export const SheetLayer = ({ children }: { children: ReactNode }) => <g className="sheet-layer">{children}</g>

/** The area of one cabinet on a plan, to pick it; `selected` is the one picked. Hover shows it. */
export const PickBox = ({ id, box, selected }: { id: number | string; box: Box; selected: boolean }) => (
  <rect data-pick={id} x={box.x} y={box.y} width={box.w} height={box.h} className={cx('pick-box', selected && 'selected')} />
)

/** The name of the cabinet under its area. */
export const PickName = ({ box, children }: { box: Box; children: string }) => (
  <text x={box.x + box.w / 2} y={box.y + box.h - 2} className="pick-name" fontSize={Math.min(3.2, box.w / 9)} textAnchor="middle">
    {children}
  </text>
)

/** A sketch as it was stored: the underlay picture, straight strokes (dashed where they are not measured), free ink and marks with their symbols. `line` is the stroke width of the world. */
export function SketchLayer({ underlay, strokes, inks, marks, line }: {
  underlay?: { href: string; width: number; height: number }
  strokes: { id: string; from: Point; to: Point; dashed: boolean }[]
  inks: Point[][]
  marks: { id: string; at: Point; symbol: string }[]
  line: number
}) {
  return (
    <>
      {underlay && <image href={underlay.href} x={0} y={0} width={underlay.width} height={underlay.height} className="sketch-underlay" />}
      {strokes.map((s) => (
        <line
          key={s.id}
          x1={s.from.x}
          y1={s.from.y}
          x2={s.to.x}
          y2={s.to.y}
          className="sketch-stroke"
          strokeWidth={line}
          strokeDasharray={s.dashed ? `${line * 4} ${line * 3}` : undefined}
        />
      ))}
      {inks.map((points, i) => (
        <polyline key={i} points={points.map((p) => `${p.x},${p.y}`).join(' ')} className="sketch-ink" strokeWidth={line} />
      ))}
      {marks.map((m) => (
        <g key={m.id}>
          <circle cx={m.at.x} cy={m.at.y} r={line * 6} className="sketch-mark" strokeWidth={line} />
          <text x={m.at.x} y={m.at.y + line * 2.5} fontSize={line * 7} textAnchor="middle" className="sketch-mark-text">
            {m.symbol.slice(0, 2)}
          </text>
        </g>
      ))}
    </>
  )
}

// --- Rows beside a sketch

/** A drawing layer as the label of a row: its name and how much lies on it; `on` for the layer drawn on. */
export const LayerButton = ({ name, count, on, onClick }: { name: string; count: number; on: boolean; onClick: () => void }) => (
  <button className={cx('layer-button', on && 'on')} onClick={onClick}>
    {name}
    <span className="counter">{count || ''}</span>
  </button>
)

// --- The pages of a moodboard

/** Numbered buttons for the pages of a moodboard, the current one inverted; `children` follow, such as the button that adds a page. */
export const PageTabs = ({ count, current, label, onPick, children }: { count: number; current: number; label: (page: number) => string; onPick: (page: number) => void; children?: ReactNode }) => (
  <div className="page-tabs">
    {Array.from({ length: count }, (_, i) => (
      <button key={i} className={cx(i === current && 'on')} onClick={() => onPick(i)} aria-label={label(i + 1)}>
        {i + 1}
      </button>
    ))}
    {children}
  </div>
)

/** The stage that centres one page and gives it all the room. */
export const PageStage = (props: Omit<ComponentProps<'div'>, 'className'>) => <div className="page-stage" {...props} />

/** One page, white paper, `width` by `height`. */
export const PageSheet = ({ width, height, ...rest }: Omit<ComponentProps<'div'>, 'className' | 'style'> & { width: number; height: number }) => (
  <div className="page-sheet" style={{ width, height }} {...rest} />
)

/** A piece on a page, at `at`; `selected` rings it. */
export const PageItem = ({ at, selected, picture, ...rest }: Omit<ComponentProps<'div'>, 'className' | 'style'> & { at: { left: number; top: number; width: number; height: number }; selected?: boolean; picture?: boolean }) => (
  <div className={cx('page-item', selected && 'selected', picture && 'picture')} style={at} {...rest} />
)

/** The picture of a piece, as large as the piece. */
export const PagePicture = ({ src }: { src: string }) => <img className="page-picture" src={src} alt="" draggable={false} />

/** The text of a piece, set at `fontSize`. */
export const PageText = ({ fontSize, children }: { fontSize: number; children: ReactNode }) => (
  <div className="page-text" style={{ fontSize }}>
    {children}
  </div>
)

/** The field a text piece is edited in. */
export const PageTextArea = ({ fontSize, ...rest }: Omit<ComponentProps<'textarea'>, 'className' | 'style'> & { fontSize: number }) => (
  <textarea className="page-text" style={{ fontSize }} {...rest} />
)

/** The handle at the corner of the selected piece that resizes it. */
export const PageHandle = (props: Omit<ComponentProps<'i'>, 'className'>) => <i className="page-handle" {...props} />

// --- Paper

/** A sketch on paper as a measuring sheet: the title block (label and value pairs), the picture, the measures as a list with their sum, and a caption. */
export const PrintedSketch = ({ picture, caption, facts = [], rows = [], total }: {
  picture: string; caption: string; facts?: [string, string][]; rows?: [string, string][]; total?: [string, string]
}) => (
  <figure className="printed-sketch">
    {facts.length > 0 && (
      <dl className="printed-facts">
        {facts.map(([label, value]) => (
          <div key={label}>
            <dt>{label}</dt>
            <dd>{value}</dd>
          </div>
        ))}
      </dl>
    )}
    <img src={picture} alt="" />
    {rows.length > 0 && (
      <table className="printed-measures">
        <tbody>
          {rows.map(([label, value], i) => (
            <tr key={i}>
              <td>{label}</td>
              <td>{value}</td>
            </tr>
          ))}
          {total && (
            <tr className="total">
              <td>{total[0]}</td>
              <td>{total[1]}</td>
            </tr>
          )}
        </tbody>
      </table>
    )}
    <figcaption>{caption}</figcaption>
  </figure>
)

/** One moodboard page on paper, `width` by `height` points; its pieces are laid out where they sit (each a picture or a text with its own place).
 *  On paper of another size (`paper`, in points) the layout is scaled to fit and centred, so nothing is cut. */
export const PrintedPage = ({ width, height, paper, children }: { width: number; height: number; paper?: { width: number; height: number }; children: ReactNode }) => {
  const sheet = paper ?? { width, height }
  const scale = Math.min(sheet.width / width, sheet.height / height)
  return (
    <section className="printed-page" style={{ width: `${sheet.width}pt`, height: `${sheet.height}pt` }}>
      <div
        className="printed-fit"
        style={{ zoom: scale, width: `${width}pt`, height: `${height}pt`, left: `${(sheet.width - width * scale) / 2 / scale}pt`, top: `${(sheet.height - height * scale) / 2 / scale}pt` }}
      >
        {children}
      </div>
    </section>
  )
}
