import { type PointerEvent, useEffect, useMemo, useRef, useState } from "react";
import { CanvasStage, GlassPanel, LayerButton, PrintedSketch, StageCorner, StageHandle, StageNotice, StageTray, SymbolButton, Swatches, TextButton, ToolTray } from "../../chrome";
import { BlockHead, BlockNote, Buttons, FieldRow, Slider, Toggle, ValueField, MenuChevron, showMenu } from "../../chrome";
import { readNumber } from "../../../shared/basics";
import { exportFile, fileBlob, keepFile, pickFiles, pictureOf } from "../../core/files";
import { fail, notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import { useFileUrl } from "../stash/cards";
import { t } from "../../core/texts";
import { pdf } from "../../core/print";
import { pageSize, paperMenu } from "../../core/paper";
import {
  drafts,
  editSketch,
  LAYERS,
  type Layer,
  type Point,
  sketchOf,
  type Stroke,
  useSketch,
} from "./drafts";
import * as s from "./sketching";

export type Tool = "pen" | "line" | "eraser" | "measure" | "calibrate" | "pan";
const TOOLS: [Tool, string, "pen" | "line" | "eraser" | "measure" | "calibrate" | "select", string][] = [
  ["pen", t("draws.tool.pen"), "pen", "p"],
  ["line", t("draws.tool.line"), "line", "l"],
  ["eraser", t("draws.tool.eraser"), "eraser", "e"],
  ["measure", t("draws.tool.measure"), "measure", "m"],
  ["calibrate", t("draws.kalibrieren"), "calibrate", "k"],
  ["pan", t("draws.tool.pan"), "select", "v"],
];

const brush = createStore("brush", {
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

async function choosePhoto(files?: File[]) {
  const [chosen] = files ?? (await pickFiles("image/*,application/pdf", false));
  const file = chosen && (await pictureOf(chosen));
  if (!file) return;
  const bitmap = await createImageBitmap(file);
  const stored = await keepFile(file);
  editSketch((d) => ({ ...d, photo: { ...stored, width: bitmap.width, height: bitmap.height } }));
  bitmap.close();
}

export function SketchCanvas() {
  const sketch = useSketch();
  const tools = brush.use();
  const key = drafts.use().current;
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

  // Finished strokes and measures are painted once into a picture of their own; panning and zooming only draw that picture, so long sketches stay smooth.
  const work = useMemo(() => {
    const picture = Object.assign(document.createElement("canvas"), { width: s.SHEET_WIDTH * 2, height: height * 2 });
    const ctx = picture.getContext("2d")!;
    ctx.scale(2, 2);
    sketch.strokes.filter((x) => s.shownIn(sketch, x.layer)).forEach((x) => s.paintStroke(ctx, x));
    sketch.measures.filter((x) => s.shownIn(sketch, x.layer)).forEach((x) => s.paintMeasure(ctx, sketch, x));
    return picture;
  }, [sketch.strokes, sketch.measures, sketch.hidden, sketch.scale, height]);

  // Finished work sits on its own canvas; while drawing only the new stroke is painted.
  useEffect(() => {
    const ctx = prepare(base.current!);
    ctx.fillStyle = s.paint("sheet");
    ctx.fillRect(0, 0, s.SHEET_WIDTH, height);
    if (photo) {
      ctx.globalAlpha = sketch.opacity;
      ctx.drawImage(photo, 0, 0, s.SHEET_WIDTH, height);
      ctx.globalAlpha = 1;
    }
    if (sketch.vanishing.on) s.paintGrid(ctx, sketch, height);
    ctx.drawImage(work, 0, 0, s.SHEET_WIDTH, height);
    prepare(live.current!);
  }, [work, sketch.vanishing, sketch.opacity, photo, view.zoom, view.x, view.y, size.w, size.h]);

  const screen = (event: { clientX: number; clientY: number }): Point => {
    const rect = box.current!.getBoundingClientRect();
    return [event.clientX - rect.left, event.clientY - rect.top];
  };
  const sheet = (at: Point): Point => [(at[0] - view.x) / view.zoom, (at[1] - view.y) / view.zoom];
  const pressure = (event: PointerEvent) => (event.pointerType === "pen" ? event.pressure : 0.5);

  const erase = (at: Point) =>
    editSketch((d) => {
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
      return editSketch((d) => ({ ...d, vanishing: { ...d.vanishing, [current.kind]: point } }), "vanishing");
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
      editSketch((d) => ({ ...d, strokes: [...d.strokes, stroke] }));
    }
    if (current.kind === "measure" && moved)
      editSketch((d) => ({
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
      const zoom = view.zoom * Math.exp(-event.deltaY / 100);
      const point = sheet(at);
      setView({ zoom, x: at[0] - point[0] * zoom, y: at[1] - point[1] * zoom });
    };
    element.addEventListener("wheel", wheel, { passive: false });
    return () => element.removeEventListener("wheel", wheel);
  });

  const calibrating = pending.use().calibrate;
  const handles = sketch.vanishing.on ? [sketch.vanishing.a, sketch.vanishing.b] : [];
  return (
    <CanvasStage
      ref={box}
      cursor={tools.tool === "pan" ? "grab" : "crosshair"}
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
        <StageHandle key={i} x={point[0] * view.zoom + view.x} y={point[1] * view.zoom + view.y} />
      ))}
      <StageCorner>
        <GlassPanel round>
          <TextButton
            onClick={() =>
              views.set((v) => ({ of: Object.fromEntries(Object.entries(v.of).filter(([id]) => id !== key)) }))
            }
          >
            {Math.round(view.zoom * 100)} {t("draws.einpassen")}
          </TextButton>
        </GlassPanel>
      </StageCorner>
      <StageTray>
        <ToolTray
          tools={TOOLS.map(([id, name, icon, key]) => ({ id, icon, help: `${name} (${key.toUpperCase()})` }))}
          value={tools.tool}
          onChange={(tool) => brush.set({ tool: tool as Tool })}
          trail={
            <Swatches
              colors={s.INKS.map((ink) => `var(--color-${ink})`)}
              names={s.INKS.map((ink) => t("draws.sketch.ink", t("draws.ink." + ink)))}
              value={`var(--color-${tools.ink})`}
              onChange={(color) => brush.set({ ink: color.slice("var(--color-".length, -1) as typeof tools.ink })}
            />
          }
        />
      </StageTray>
      {calibrating && (
        <StageNotice>
          <GlassPanel>
            <span>{t("draws.wieLangIstDie")}</span>
            <input
              autoFocus
              inputMode="decimal"
              aria-label={t("draws.langeInMillimetern")}
              placeholder="mm"
              onKeyDown={(e) => {
                e.stopPropagation();
                if (e.key === "Escape") pending.set({ calibrate: null });
                if (e.key !== "Enter") return;
                const mm = readNumber(e.currentTarget.value, { kind: "guess" });
                if (!mm || mm <= 0) return;
                editSketch((d) => ({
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
                notify(t("draws.unterlageKalibriert"));
              }}
            />
          </GlassPanel>
        </StageNotice>
      )}
    </CanvasStage>
  );
}

async function exportSketch(as: "png" | "pdf", format?: string) {
  const sketch = sketchOf();
  const title = drafts.get().title;
  let photo: ImageBitmap | null = null;
  if (sketch.photo) {
    const blob = await fileBlob(sketch.photo.id);
    if (!blob) return void fail(t("draws.dasFotoLiegtNicht"));
    photo = await createImageBitmap(blob);
  }
  const canvas = s.render(sketch, photo);
  if (as === "png") {
    canvas.toBlob((blob) => blob && void exportFile(`${title}.png`, blob), "image/png");
    return;
  }
  const picture = canvas.toDataURL("image/png");
  const saved = await pdf(
    title,
    <PrintedSketch
      picture={picture}
      caption={t("draws.sketch.paper", title, new Date().toLocaleDateString())}
      facts={[
        [t("draws.print.project"), title],
        [t("draws.print.date"), new Date().toLocaleDateString()],
        [t("draws.print.scale"), sketch.scale ? t("draws.print.calibrated") : t("draws.print.uncalibrated")],
        [t("draws.print.sheet"), "1"],
      ]}
      rows={sketch.measures.filter((m) => s.shownIn(sketch, m.layer) && m.layer !== "note").map((m, i): [string, string] => [t("draws.ma", i + 1), `${s.measureText(sketch, m)} mm`])}
      total={sketch.measures.some((m) => m.value !== undefined) ? [t("draws.chain.sum"), `${sketch.measures.reduce((sum, m) => sum + (m.value ?? 0), 0).toLocaleString()} mm`] : undefined}
    />,
    pageSize("landscape", format),
  );
  if (saved) notify(t("shell.file.saved", saved.split("/").pop() ?? saved));
}

export function SketchInspector() {
  const sketch = useSketch();
  const tools = brush.use();
  const count = (layer: Layer) =>
    sketch.strokes.filter((x) => x.layer === layer).length + sketch.measures.filter((x) => x.layer === layer).length;
  return (
    <>
      <Slider label={t("draws.field.width")} min={1} max={16} value={tools.width} unit="pt" onChange={(width) => brush.set({ width })} />
      <BlockHead>{t("draws.layers")}</BlockHead>
      {LAYERS.map((id) => [id, t("draws.layer.draw." + id)] as const).map(([id, name]) => (
        <FieldRow
          key={id}
          label={
            <LayerButton name={name} count={count(id)} on={tools.layer === id} onClick={() => brush.set({ layer: id })} />
          }
          sub={id === "note" ? t("draws.sketch.neverOutput") : undefined}
        >
          <SymbolButton
            icon={sketch.hidden.includes(id) ? "eyeOff" : "eye"}
            help={t("draws.zeigenOderVerbergen", name)}
            bare
            onClick={() =>
              editSketch((d) => ({
                ...d,
                hidden: d.hidden.includes(id) ? d.hidden.filter((x) => x !== id) : [...d.hidden, id],
              }))
            }
          />
        </FieldRow>
      ))}
      <BlockHead>{t("draws.fluchtpunkte")}</BlockHead>
      <FieldRow label={t("draws.rasterZeigen")} sub={t("draws.punkteMitDerMaus")}>
        <Toggle
          label={t("draws.rasterZeigen")}
          on={sketch.vanishing.on}
          onChange={(on) => editSketch((d) => ({ ...d, vanishing: { ...d.vanishing, on } }))}
        />
      </FieldRow>
      <FieldRow label={t("draws.stiftRastetEin")} sub={t("draws.sonstMitGedruckterUmschalttaste")}>
        <Toggle label={t("draws.stiftRastetEin")} on={tools.snapPen} onChange={(snapPen) => brush.set({ snapPen })} />
      </FieldRow>
      <BlockHead>{t("draws.underlay")}</BlockHead>
      {sketch.photo && (
        <Slider
          label={t("draws.deckkraftDerUnterlage")}
          min={10}
          max={100}
          step={5}
          unit="%"
          value={Math.round(sketch.opacity * 1000) / 10}
          onChange={(percent) => editSketch((d) => ({ ...d, opacity: percent / 100 }), "opacity")}
        />
      )}
      <Buttons>
        <TextButton icon="attach" onClick={() => void choosePhoto()}>
          {sketch.photo ? t("shell.photo.replace") : t("shell.photo.choose")}
        </TextButton>
        {sketch.photo && (
          <TextButton onClick={() => editSketch((d) => ({ ...d, photo: null, scale: null }))}>
            {t("shell.photo.remove")}
          </TextButton>
        )}
        {!sketch.scale && <TextButton onClick={() => brush.set({ tool: "calibrate" })}>{t("draws.kalibrieren")}</TextButton>}
      </Buttons>
      {!sketch.scale && (
        <BlockNote>{t("draws.nochNichtKalibriertEine")}</BlockNote>
      )}
      {sketch.measures.length > 0 && <BlockHead>{t("stash.role.group.measures")}</BlockHead>}
      {sketch.measures.some((m) => m.value !== undefined) && (
        <FieldRow label={t("draws.chain.sum")}>
          <span className="value-text">{sketch.measures.reduce((sum, m) => sum + (m.value ?? 0), 0).toLocaleString()} mm</span>
        </FieldRow>
      )}
      {sketch.measures.map((measure, i) => (
        <FieldRow key={measure.id} label={t("draws.ma", i + 1)}>
          <ValueField
            single
            label={t("draws.maInMm", i + 1)}
            prompt={s.measureText(sketch, measure)}
            value={measure.value === undefined ? "" : String(Math.round(measure.value))}
            onChange={(v) =>
              editSketch((d) => ({
                ...d,
                measures: patch(d.measures, measure.id, {
                  value: readNumber(v, { kind: "guess" }),
                  origin: readNumber(v, { kind: "guess" }) ? "measured" : "estimated",
                }),
              }))
            }
          />
          <SymbolButton
            icon="close"
            help={t("draws.maEntfernen")}
            bare
            onClick={() => editSketch((d) => ({ ...d, measures: d.measures.filter((x) => x.id !== measure.id) }))}
          />
        </FieldRow>
      ))}
    </>
  );
}

export const SketchFoot = () => (
  <>
    <span className="spacer" />
    <TextButton onClick={() => void exportSketch("png")}>{t("draws.board.picture")}</TextButton>
    <TextButton accent icon="export" onClick={() => void exportSketch("pdf")} onContextMenu={(event) => showMenu(event, paperMenu((format) => void exportSketch("pdf", format)))}>
      {t("draws.compile.offer.pdf")}
    </TextButton>
    <MenuChevron help={t("chrome.paper")} entries={paperMenu((format) => void exportSketch("pdf", format))} />
  </>
);

/** Escape ends a calibration that waits for its length, else goes back to the pen. */
export function escapeSketch() {
  if (pending.get().calibrate) pending.set({ calibrate: null });
  else if (brush.get().tool !== "pen") brush.set({ tool: "pen" });
}

export function sketchKeys(event: KeyboardEvent) {
  const tool = TOOLS.find(([, , , key]) => key === event.key.toLowerCase());
  if (tool && drafts.get().current) brush.set({ tool: tool[0] });
}
