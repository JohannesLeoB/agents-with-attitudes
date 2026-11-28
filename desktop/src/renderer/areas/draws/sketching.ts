import type { Layer, Measure, Point, Sketch, Stroke } from "./drafts";

export const SHEET_WIDTH = 2000;
export const BLANK_HEIGHT = 1400;
/** Pen inks, named by colour token; the sketch is paper, so it paints in the sheet's colours. */
export const INKS = ["sheetInk", "sheetInkTertiary", "sheetLineStrong", "sheet", "signal"];
/** A colour token's value, for painting on a canvas. */
export const paint = (name: string) => getComputedStyle(document.documentElement).getPropertyValue(`--color-${name}`).trim();
export const sheetHeight = (sketch: Sketch) =>
  sketch.photo ? Math.round((SHEET_WIDTH * sketch.photo.height) / sketch.photo.width) : BLANK_HEIGHT;

export const distance = (a: Point, b: Point) => Math.hypot(b[0] - a[0], b[1] - a[1]);

/** Distance from p to the segment a–b. */
export function reach(p: Point, a: Point, b: Point) {
  const dx = b[0] - a[0];
  const dy = b[1] - a[1];
  const t = Math.max(0, Math.min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy || 1)));
  return distance(p, [a[0] + t * dx, a[1] + t * dy]);
}

/** Straightens a direction to the vanishing points, or to level and plumb. */
export function snap(sketch: Sketch, start: Point, end: Point): Point {
  const targets: Point[] = [
    [start[0] + 1, start[1]],
    [start[0], start[1] + 1],
  ];
  if (sketch.vanishing.on) targets.push(sketch.vanishing.a, sketch.vanishing.b);
  const dx = end[0] - start[0];
  const dy = end[1] - start[1];
  let best: { point: Point; off: number } | null = null;
  for (const target of targets) {
    const length = distance(start, target) || 1;
    const ux = (target[0] - start[0]) / length;
    const uy = (target[1] - start[1]) / length;
    const along = dx * ux + dy * uy;
    const point: Point = [start[0] + ux * along, start[1] + uy * along];
    const off = distance(point, end);
    if (!best || off < best.off) best = { point, off };
  }
  return best!.point;
}

export const touches = (stroke: Stroke, p: Point, radius: number) =>
  stroke.points.some(
    (point, i) =>
      reach(p, [point[0], point[1]], [(stroke.points[i + 1] ?? point)[0], (stroke.points[i + 1] ?? point)[1]]) <
      radius + stroke.width / 2,
  );

export function paintStroke(ctx: CanvasRenderingContext2D, stroke: Stroke) {
  const dim = stroke.layer === "existing" ? 0.65 : 1;
  ctx.globalAlpha = dim;
  ctx.strokeStyle = paint(stroke.ink);
  ctx.fillStyle = paint(stroke.ink);
  ctx.lineCap = "round";
  ctx.lineJoin = "round";
  ctx.setLineDash(stroke.layer === "remove" ? [14, 10] : []);
  const { points, width } = stroke;
  if (points.length === 1) {
    ctx.beginPath();
    ctx.arc(points[0][0], points[0][1], (width * (0.4 + points[0][2])) / 2, 0, Math.PI * 2);
    ctx.fill();
  }
  // Segments between midpoints give a smooth line whose width follows the pen pressure.
  let from: [number, number] = [points[0][0], points[0][1]];
  for (let i = 1; i < points.length; i++) {
    const [x, y, pressure] = points[i];
    const next = points[i + 1];
    const to: [number, number] = next ? [(x + next[0]) / 2, (y + next[1]) / 2] : [x, y];
    ctx.lineWidth = width * (0.4 + 1.2 * pressure);
    ctx.beginPath();
    ctx.moveTo(...from);
    ctx.quadraticCurveTo(x, y, ...to);
    ctx.stroke();
    from = to;
  }
  ctx.globalAlpha = 1;
  ctx.setLineDash([]);
}

export const measureText = (sketch: Sketch, measure: Measure) => {
  if (measure.value !== undefined) return `${Math.round(measure.value)}`;
  return sketch.scale ? `≈ ${Math.round(distance(measure.a, measure.b) * sketch.scale)}` : "?";
};

export function paintMeasure(ctx: CanvasRenderingContext2D, sketch: Sketch, measure: Measure) {
  const { a, b } = measure;
  const angle = Math.atan2(b[1] - a[1], b[0] - a[0]);
  ctx.strokeStyle = paint("sheetInk");
  ctx.lineWidth = 2.5;
  ctx.beginPath();
  ctx.moveTo(...a);
  ctx.lineTo(...b);
  for (const [x, y] of [a, b]) {
    ctx.moveTo(x - 14 * Math.sin(angle), y + 14 * Math.cos(angle));
    ctx.lineTo(x + 14 * Math.sin(angle), y - 14 * Math.cos(angle));
  }
  ctx.stroke();
  const mid: Point = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
  const text = measureText(sketch, measure);
  ctx.font = "500 30px Geist, sans-serif";
  const w = ctx.measureText(text).width + 52;
  ctx.fillStyle = paint("sheet");
  ctx.beginPath();
  ctx.roundRect(mid[0] - w / 2, mid[1] - 24, w, 48, 24);
  ctx.fill();
  ctx.stroke();
  ctx.fillStyle = paint("sheetInk");
  ctx.textBaseline = "middle";
  ctx.textAlign = "left";
  ctx.fillText(text, mid[0] - w / 2 + 16, mid[1] + 1);
  const dot: Point = [mid[0] + w / 2 - 20, mid[1]];
  ctx.beginPath();
  ctx.arc(...dot, 7, 0, Math.PI * 2);
  if (measure.origin === "measured") ctx.fill();
  else ctx.stroke();
  if (measure.origin === "adopted") {
    ctx.beginPath();
    ctx.arc(...dot, 3, 0, Math.PI * 2);
    ctx.fill();
  }
}

export function paintGrid(ctx: CanvasRenderingContext2D, sketch: Sketch, height: number) {
  const { a, b } = sketch.vanishing;
  ctx.strokeStyle = paint("sheetLine");
  ctx.lineWidth = 1.2;
  ctx.beginPath();
  ctx.moveTo(-2000, a[1]);
  ctx.lineTo(SHEET_WIDTH + 2000, b[1]);
  for (const point of [a, b])
    for (let i = 0; i <= 10; i++) {
      const target: Point = [point === a ? SHEET_WIDTH : 0, -height / 2 + (i * height * 2) / 10];
      ctx.moveTo(...point);
      ctx.lineTo(...target);
    }
  ctx.stroke();
}

export const shownIn = (sketch: Sketch, layer: Layer) => !sketch.hidden.includes(layer);

/** The picture as it is handed out: no grid, and notes stay at home. */
export function render(sketch: Sketch, photo: CanvasImageSource | null) {
  const height = sheetHeight(sketch);
  const canvas = Object.assign(document.createElement("canvas"), { width: SHEET_WIDTH, height });
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = paint("sheet");
  ctx.fillRect(0, 0, SHEET_WIDTH, height);
  if (photo) {
    ctx.globalAlpha = sketch.opacity;
    ctx.drawImage(photo, 0, 0, SHEET_WIDTH, height);
    ctx.globalAlpha = 1;
  }
  const out = (layer: Layer) => layer !== "note" && shownIn(sketch, layer);
  sketch.strokes.filter((s) => out(s.layer)).forEach((s) => paintStroke(ctx, s));
  sketch.measures.filter((m) => out(m.layer)).forEach((m) => paintMeasure(ctx, sketch, m));
  return canvas;
}
