import { jsPDF } from "jspdf";
import { type PointerEvent, useEffect, useRef, useState } from "react";
import { cx, SymbolButton, TextButton } from "../../chrome/basics";
import { BlockHead, BlockNote, Buttons, FieldRow, Segmented, Toggle, ValueField } from "../../chrome/fields";
import { parseNumber } from "../../core/csv";
import { exportFile, fileBlob, keepFile, pickFiles } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import { useFileUrl } from "../stash/cards";
import {
  dataOf,
  draws,
  edit,
  LAYERS,
  type Layer,
  ORIGINS,
  type Origin,
  type Point,
  type Sketch,
  type Stroke,
  type Work,
} from "./model";
import * as s from "./sketching";

export type Tool = "pen" | "line" | "eraser" | "measure" | "calibrate" | "pan";
export const TOOLS: [Tool, string, "pen" | "line" | "eraser" | "measure" | "calibrate" | "select", string][] = [
  ["pen", "Stift", "pen", "p"],
  ["line", "Linie", "line", "l"],
  ["eraser", "Radierer", "eraser", "e"],
  ["measure", "Maß", "measure", "m"],
  ["calibrate", "Kalibrieren", "calibrate", "k"],
  ["pan", "Verschieben", "select", "v"],
];

export const brush = createStore("brush", {
  tool: "pen" as Tool,
  ink: s.INKS[0],
  width: 4,
  layer: "new" as Layer,
  snapPen: false,
});
/** Where each sheet was left. */
const views = createStore("sketch-views", { of: {} as Record<string, { zoom: number; x: number; y: number }> });
const pending = createStore("sketch-pending", { calibrate: null as { a: Point; b: Point } | null });

function useImage(url: string | undefined) {
  const [image, setImage] = useState<HTMLImageElement | null>(null);
  useEffect(() => {
    setImage(null);
    if (!url) return;
    const next = new Image();
    next.onload = () => setImage(next);
    next.src = url;
  }, [url]);
  return image;
}

export async function choosePhoto(files?: File[]) {
  const [file] = files ?? (await pickFiles("image/*", false));
  if (!file?.type.startsWith("image/")) return;
  const bitmap = await createImageBitmap(file);
  const stored = await keepFile(file);
  edit<Sketch>((d) => ({ ...d, photo: { ...stored, width: bitmap.width, height: bitmap.height } }));
  bitmap.close();
}

export function SketchCanvas({ work }: { work: Work }) {
  const sketch = dataOf<Sketch>(work);
  const tools = brush.use();
  const key = `${work.id}/${work.variant}`;
  const saved = views.use().of[key];
  const box = useRef<HTMLDivElement>(null);
  const base = useRef<HTMLCanvasElement>(null);
  const live = useRef<HTMLCanvasElement>(null);
  const drag = useRef<{ kind: string; start: Point; screen: Point; points: Stroke["points"] } | null>(null);
  const [size, setSize] = useState({ w: 800, h: 600 });
  const photo = useImage(useFileUrl(sketch.photo?.id));
  const height = s.sheetHeight(sketch);

  useEffect(() => {
    const observer = new ResizeObserver(([entry]) =>
      setSize({ w: entry.contentRect.width, h: entry.contentRect.height }),
    );
    observer.observe(box.current!);
    return () => observer.disconnect();
  }, []);

  const fit = Math.min(size.w / s.SHEET_WIDTH, size.h / height) * 0.94;
  const view = saved ?? { zoom: fit, x: (size.w - s.SHEET_WIDTH * fit) / 2, y: (size.h - height * fit) / 2 };
  const setView = (next: typeof view) => views.set((v) => ({ of: { ...v.of, [key]: next } }));
  const ratio = window.devicePixelRatio || 1;

  const prepare = (canvas: HTMLCanvasElement) => {
    const ctx = canvas.getContext("2d")!;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.setTransform(ratio * view.zoom, 0, 0, ratio * view.zoom, ratio * view.x, ratio * view.y);
    return ctx;
  };

  // Finished work sits on its own canvas; while drawing only the new stroke is painted.
  useEffect(() => {
    const ctx = prepare(base.current!);
    ctx.fillStyle = "#ffffff";
    ctx.fillRect(0, 0, s.SHEET_WIDTH, height);
    if (photo) {
      ctx.globalAlpha = sketch.opacity;
      ctx.drawImage(photo, 0, 0, s.SHEET_WIDTH, height);
      ctx.globalAlpha = 1;
    }
    if (sketch.vanishing.on) s.paintGrid(ctx, sketch, height);
    sketch.strokes.filter((x) => s.shownIn(sketch, x.layer)).forEach((x) => s.paintStroke(ctx, x));
    sketch.measures.filter((x) => s.shownIn(sketch, x.layer)).forEach((x) => s.paintMeasure(ctx, sketch, x));
    prepare(live.current!);
  }, [sketch, photo, view.zoom, view.x, view.y, size.w, size.h]);

  const screen = (event: { clientX: number; clientY: number }): Point => {
    const rect = box.current!.getBoundingClientRect();
    return [event.clientX - rect.left, event.clientY - rect.top];
  };
  const sheet = (at: Point): Point => [(at[0] - view.x) / view.zoom, (at[1] - view.y) / view.zoom];
  const pressure = (event: PointerEvent) => (event.pointerType === "pen" ? event.pressure : 0.5);

  const erase = (at: Point) =>
    edit<Sketch>((d) => {
      const radius = 10 / view.zoom;
      const strokes = d.strokes.filter((x) => !(s.shownIn(d, x.layer) && s.touches(x, at, radius)));
      const measures = d.measures.filter((x) => !(s.shownIn(d, x.layer) && s.reach(at, x.a, x.b) < radius));
      return strokes.length === d.strokes.length && measures.length === d.measures.length
        ? d
        : { ...d, strokes, measures };
    }, "erase");

  const down = (event: PointerEvent) => {
    if (event.button !== 0 && event.button !== 1) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    const at = screen(event);
    const start = sheet(at);
    const handle = sketch.vanishing.on
      ? (["a", "b"] as const).find((id) => s.distance(sketch.vanishing[id], start) < 16 / view.zoom)
      : undefined;
    const kind = event.button === 1 || tools.tool === "pan" ? "pan" : (handle ?? tools.tool);
    drag.current = { kind, start, screen: at, points: [[start[0], start[1], pressure(event)]] };
    if (kind === "eraser") erase(start);
  };

  const move = (event: PointerEvent) => {
    const current = drag.current;
    if (!current) return;
    const at = screen(event);
    const point = sheet(at);
    if (current.kind === "pan") {
      setView({ zoom: view.zoom, x: view.x + at[0] - current.screen[0], y: view.y + at[1] - current.screen[1] });
      current.screen = at;
      return;
    }
    if (current.kind === "a" || current.kind === "b")
      return edit<Sketch>((d) => ({ ...d, vanishing: { ...d.vanishing, [current.kind]: point } }), "vanishing");
    if (current.kind === "eraser") return erase(point);
    const straight = current.kind !== "pen" || tools.snapPen || event.shiftKey;
    const end = current.kind !== "calibrate" && straight ? s.snap(sketch, current.start, point) : point;
    if (straight) current.points = [current.points[0], [end[0], end[1], 0.5]];
    else current.points.push([point[0], point[1], pressure(event)]);
    const ctx = prepare(live.current!);
    if (current.kind === "pen" || current.kind === "line")
      s.paintStroke(ctx, { id: "", layer: tools.layer, ink: tools.ink, width: tools.width, points: current.points });
    else s.paintMeasure(ctx, sketch, { id: "", layer: tools.layer, a: current.start, b: end, origin: "estimated" });
  };

  const up = () => {
    const current = drag.current;
    drag.current = null;
    if (!current) return;
    const last = current.points[current.points.length - 1];
    const end: Point = [last[0], last[1]];
    const moved = s.distance(current.start, end) > 6 / view.zoom;
    if (current.kind === "pen" || current.kind === "line") {
      if (current.kind === "line" && !moved) return;
      const stroke: Stroke = {
        id: newId(),
        layer: tools.layer,
        ink: tools.ink,
        width: tools.width,
        points: current.points,
      };
      edit<Sketch>((d) => ({ ...d, strokes: [...d.strokes, stroke] }));
    }
    if (current.kind === "measure" && moved)
      edit<Sketch>((d) => ({
        ...d,
        measures: [...d.measures, { id: newId(), layer: tools.layer, a: current.start, b: end, origin: "estimated" }],
      }));
    if (current.kind === "calibrate" && moved) pending.set({ calibrate: { a: current.start, b: end } });
  };

  useEffect(() => {
    const element = box.current!;
    const wheel = (event: WheelEvent) => {
      event.preventDefault();
      const at = screen(event);
      if (!event.ctrlKey && !event.metaKey)
        return setView({ zoom: view.zoom, x: view.x - event.deltaX, y: view.y - event.deltaY });
      const zoom = Math.max(0.1, Math.min(6, view.zoom * Math.exp(-event.deltaY / 100)));
      const point = sheet(at);
      setView({ zoom, x: at[0] - point[0] * zoom, y: at[1] - point[1] * zoom });
    };
    element.addEventListener("wheel", wheel, { passive: false });
    return () => element.removeEventListener("wheel", wheel);
  });

  const calibrating = pending.use().calibrate;
  const handles = sketch.vanishing.on ? [sketch.vanishing.a, sketch.vanishing.b] : [];
  return (
    <div
      ref={box}
      className={cx("sketch", tools.tool)}
      onPointerDown={down}
      onPointerMove={move}
      onPointerUp={up}
      onPointerCancel={() => (drag.current = null)}
      onDragOver={(e) => e.preventDefault()}
      onDrop={(e) => {
        e.preventDefault();
        void choosePhoto(Array.from(e.dataTransfer.files));
      }}
    >
      <canvas ref={base} width={size.w * ratio} height={size.h * ratio} />
      <canvas ref={live} width={size.w * ratio} height={size.h * ratio} />
      {handles.map((point, i) => (
        <i
          key={i}
          className="vanishing"
          style={{ left: point[0] * view.zoom + view.x, top: point[1] * view.zoom + view.y }}
        />
      ))}
      <div className="zoom" onPointerDown={(e) => e.stopPropagation()}>
        <TextButton
          onClick={() =>
            views.set((v) => ({ of: Object.fromEntries(Object.entries(v.of).filter(([id]) => id !== key)) }))
          }
        >
          {Math.round(view.zoom * 100)} % · Einpassen
        </TextButton>
      </div>
      {calibrating && (
        <div className="calibrate" onPointerDown={(e) => e.stopPropagation()}>
          <span>Wie lang ist die Strecke?</span>
          <input
            autoFocus
            inputMode="decimal"
            aria-label="Länge in Millimetern"
            placeholder="mm"
            onKeyDown={(e) => {
              e.stopPropagation();
              if (e.key === "Escape") pending.set({ calibrate: null });
              if (e.key !== "Enter") return;
              const mm = parseNumber(e.currentTarget.value);
              if (!mm || mm <= 0) return;
              edit<Sketch>((d) => ({
                ...d,
                scale: mm / s.distance(calibrating.a, calibrating.b),
                measures: [
                  ...d.measures,
                  {
                    id: newId(),
                    layer: tools.layer,
                    a: calibrating.a,
                    b: calibrating.b,
                    value: mm,
                    origin: "measured",
                  },
                ],
              }));
              pending.set({ calibrate: null });
              brush.set({ tool: "measure" });
              notify("Unterlage kalibriert");
            }}
          />
        </div>
      )}
    </div>
  );
}

async function exportSketch(work: Work, as: "png" | "pdf") {
  const sketch = dataOf<Sketch>(work);
  let photo: ImageBitmap | null = null;
  if (sketch.photo) {
    const blob = await fileBlob(sketch.photo.id);
    if (!blob) return void notify("Das Foto liegt nicht mehr in der App");
    photo = await createImageBitmap(blob);
  }
  const canvas = s.render(sketch, photo);
  if (as === "png") {
    canvas.toBlob((blob) => blob && void exportFile(`${work.title}.png`, blob), "image/png");
    return;
  }
  const pdf = new jsPDF({ orientation: "landscape", unit: "mm", format: "a4" });
  const fit = Math.min(277 / canvas.width, 180 / canvas.height);
  pdf.addImage(
    canvas.toDataURL("image/jpeg", 0.9),
    "JPEG",
    (297 - canvas.width * fit) / 2,
    10,
    canvas.width * fit,
    canvas.height * fit,
  );
  pdf
    .setFontSize(9)
    .text(`${work.title} · ${new Date().toLocaleDateString("de-DE")} · Skizze, nicht maßverbindlich`, 10, 200);
  await exportFile(`${work.title}.pdf`, pdf.output("blob"));
}

export function SketchInspector({ work }: { work: Work }) {
  const sketch = dataOf<Sketch>(work);
  const tools = brush.use();
  const count = (layer: Layer) =>
    sketch.strokes.filter((x) => x.layer === layer).length + sketch.measures.filter((x) => x.layer === layer).length;
  return (
    <>
      <div className="tool-row">
        {TOOLS.map(([id, name, icon, key]) => (
          <SymbolButton
            key={id}
            icon={icon}
            help={`${name} (${key.toUpperCase()})`}
            on={tools.tool === id}
            onClick={() => brush.set({ tool: id })}
          />
        ))}
      </div>
      <div className="inks">
        {s.INKS.map((ink) => (
          <button
            key={ink}
            aria-label={`Tinte ${ink}`}
            className={cx(tools.ink === ink && "on")}
            style={{ background: ink }}
            onClick={() => brush.set({ ink })}
          />
        ))}
      </div>
      <FieldRow label="Breite">
        <Segmented
          value={String(tools.width)}
          onChange={(v) => brush.set({ width: Number(v) })}
          options={[
            ["2", "Fein"],
            ["4", "Mittel"],
            ["10", "Breit"],
          ]}
        />
      </FieldRow>
      <BlockHead>Ebenen</BlockHead>
      {LAYERS.map(([id, name]) => (
        <FieldRow
          key={id}
          label={
            <button className={cx("layer", tools.layer === id && "on")} onClick={() => brush.set({ layer: id })}>
              {name}
              <span className="counter">{count(id) || ""}</span>
            </button>
          }
          sub={id === "note" ? "wird nie ausgegeben" : undefined}
        >
          <SymbolButton
            icon={sketch.hidden.includes(id) ? "eyeOff" : "eye"}
            help={`${name} zeigen oder verbergen`}
            bare
            onClick={() =>
              edit<Sketch>((d) => ({
                ...d,
                hidden: d.hidden.includes(id) ? d.hidden.filter((x) => x !== id) : [...d.hidden, id],
              }))
            }
          />
        </FieldRow>
      ))}
      <BlockHead>Fluchtpunkte</BlockHead>
      <FieldRow label="Raster zeigen" sub="Punkte mit der Maus ziehen">
        <Toggle
          label="Raster zeigen"
          on={sketch.vanishing.on}
          onChange={(on) => edit<Sketch>((d) => ({ ...d, vanishing: { ...d.vanishing, on } }))}
        />
      </FieldRow>
      <FieldRow label="Stift rastet ein" sub="Sonst mit gedrückter Umschalttaste">
        <Toggle label="Stift rastet ein" on={tools.snapPen} onChange={(snapPen) => brush.set({ snapPen })} />
      </FieldRow>
      <BlockHead>Unterlage</BlockHead>
      {sketch.photo && (
        <FieldRow label="Deckkraft">
          <input
            type="range"
            min={0.1}
            max={1}
            step={0.05}
            value={sketch.opacity}
            aria-label="Deckkraft der Unterlage"
            onChange={(e) => edit<Sketch>((d) => ({ ...d, opacity: Number(e.target.value) }), "opacity")}
          />
        </FieldRow>
      )}
      <Buttons>
        <TextButton icon="attach" onClick={() => void choosePhoto()}>
          {sketch.photo ? "Foto ersetzen" : "Foto wählen"}
        </TextButton>
        {sketch.photo && (
          <TextButton onClick={() => edit<Sketch>((d) => ({ ...d, photo: null, scale: null }))}>
            Foto entfernen
          </TextButton>
        )}
        {!sketch.scale && <TextButton onClick={() => brush.set({ tool: "calibrate" })}>Kalibrieren</TextButton>}
      </Buttons>
      {!sketch.scale && (
        <BlockNote>Noch nicht kalibriert: eine bekannte Strecke ziehen und ihre Länge eintragen.</BlockNote>
      )}
      {sketch.measures.length > 0 && <BlockHead>Maße</BlockHead>}
      {sketch.measures.map((measure, i) => (
        <FieldRow key={measure.id} label={`Maß ${i + 1}`}>
          <button
            className={cx("origin", measure.origin)}
            title={ORIGINS.find(([id]) => id === measure.origin)![1]}
            aria-label="Herkunft ändern"
            onClick={() => {
              const next: Origin = ORIGINS[(ORIGINS.findIndex(([id]) => id === measure.origin) + 1) % 3][0];
              edit<Sketch>((d) => ({ ...d, measures: patch(d.measures, measure.id, { origin: next }) }));
            }}
          />
          <ValueField
            label={`Maß ${i + 1} in mm`}
            prompt={s.measureText(sketch, measure)}
            value={measure.value === undefined ? "" : String(Math.round(measure.value))}
            onChange={(v) =>
              edit<Sketch>((d) => ({
                ...d,
                measures: patch(d.measures, measure.id, {
                  value: parseNumber(v),
                  origin: parseNumber(v) ? "measured" : "estimated",
                }),
              }))
            }
          />
          <SymbolButton
            icon="close"
            help="Maß entfernen"
            bare
            onClick={() => edit<Sketch>((d) => ({ ...d, measures: d.measures.filter((x) => x.id !== measure.id) }))}
          />
        </FieldRow>
      ))}
    </>
  );
}

export const SketchFoot = ({ work }: { work: Work }) => (
  <>
    <span className="spacer" />
    <TextButton onClick={() => void exportSketch(work, "png")}>Bild</TextButton>
    <TextButton accent icon="export" onClick={() => void exportSketch(work, "pdf")}>
      PDF
    </TextButton>
  </>
);

export function sketchKeys(event: KeyboardEvent) {
  const tool = TOOLS.find(([, , , key]) => key === event.key.toLowerCase());
  if (tool && draws.get().current) brush.set({ tool: tool[0] });
}
