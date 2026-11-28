import type { Piece } from "../../core/checkout";
import { type Cabinet, type Kitchen, MATERIALS, type Origin, PACK, typeOf, WIDTHS } from "./model";
import type { Shape } from "./shapes";

export type Placed = Cabinet & { x: number; z: number; height: number; depth: number };

const heightOf = (c: Cabinet) => {
  const mount = typeOf(c.type).mount;
  return mount === "tall" ? PACK.tall - PACK.plinth : PACK.carcass;
};

export function place(kitchen: Kitchen): { floor: Placed[]; wall: Placed[] } {
  const row = (cabinets: Cabinet[], start: number) => {
    let x = start;
    return cabinets.map((c) => {
      const type = typeOf(c.type);
      const placed = {
        ...c,
        x,
        z: type.mount === "wall" ? PACK.wallBottom : PACK.plinth,
        height: heightOf(c),
        depth: type.depth,
      };
      x += c.width;
      return placed;
    });
  };
  return { floor: row(kitchen.floor, 0), wall: row(kitchen.wall, kitchen.wallStart) };
}

export const length = (placed: Placed[]) => (placed.length ? Math.max(...placed.map((p) => p.x + p.width)) : 0);

const material = (id: string) => MATERIALS.find((m) => m.id === id)?.name ?? id;
const tint = (id: string) => (PACK.tints as Record<string, string>)[id];

/** Consecutive floor cabinets carry one worktop; tall ones interrupt it. */
function worktops(floor: Placed[]) {
  const runs: { x: number; w: number }[] = [];
  for (const c of floor) {
    if (typeOf(c.type).mount !== "floor") continue;
    const last = runs[runs.length - 1];
    if (last && Math.abs(last.x + last.w - c.x) < 1) last.w += c.width;
    else runs.push({ x: c.x, w: c.width });
  }
  return runs;
}

function fronts(c: Placed, fill: string | undefined): Shape[] {
  const type = typeOf(c.type);
  const g = PACK.gap;
  const { x, z, width: w, height: h } = c;
  const panel = (px: number, py: number, pw: number, ph: number): Shape => ({
    kind: "rect",
    x: px + g / 2,
    y: py + g / 2,
    w: pw - g,
    h: ph - g,
    fill,
  });
  const handle = (px: number, py: number): Shape => ({
    kind: "line",
    x1: px - 60,
    y1: py,
    x2: px + 60,
    y2: py,
    thick: true,
  });
  const swing = (px: number, pw: number, hingeLeft: boolean, py = z, ph = h): Shape[] => {
    const near = hingeLeft ? px + pw : px;
    const far = hingeLeft ? px : px + pw;
    return [
      { kind: "line", x1: near, y1: py + ph, x2: far, y2: py + ph / 2, dash: true },
      { kind: "line", x1: far, y1: py + ph / 2, x2: near, y2: py, dash: true },
    ];
  };
  const door = (py: number, ph: number): Shape[] =>
    w >= PACK.pairFrom
      ? [
          panel(x, py, w / 2, ph),
          panel(x + w / 2, py, w / 2, ph),
          ...swing(x, w / 2, true, py, ph),
          ...swing(x + w / 2, w / 2, false, py, ph),
        ]
      : [panel(x, py, w, ph), ...swing(x, w, true, py, ph)];
  switch (type.fronts) {
    case "drawers": {
      const count = Math.max(1, c.count ?? type.count ?? 3);
      const each = h / count;
      return Array.from({ length: count }, (_, i) => [
        panel(x, z + i * each, w, each),
        handle(x + w / 2, z + (i + 1) * each - 40),
      ]).flat();
    }
    case "door":
      return door(z, h);
    case "split":
      return [...door(z, h * 0.38), ...door(z + h * 0.38, h * 0.62)];
    case "tower":
      return [
        panel(x, z, w, 700),
        { kind: "rect", x: x + 20, y: z + 720, w: w - 40, h: 590 },
        ...door(z + 1330, h - 1330),
      ];
    case "appliance":
      return [
        { kind: "rect", x: x + 20, y: z + 100, w: w - 40, h: h - 140 },
        handle(x + w / 2, z + h - 80),
        panel(x, z, w, 100),
      ];
    case "front":
      return [panel(x, z, w, h), handle(x + w / 2, z + h - 40)];
    default:
      return [
        { kind: "line", x1: x + PACK.panel, y1: z + h / 3, x2: x + w - PACK.panel, y2: z + h / 3 },
        { kind: "line", x1: x + PACK.panel, y1: z + (2 * h) / 3, x2: x + w - PACK.panel, y2: z + (2 * h) / 3 },
      ];
  }
}

const weakest = (origins: Origin[]): Origin =>
  origins.includes("estimated") ? "estimated" : origins.includes("adopted") ? "adopted" : "measured";

function chain(placed: Placed[], at: number): Shape[] {
  if (!placed.length) return [];
  const pieces: Shape[] = placed.map((c) => ({
    kind: "dimension",
    from: c.x,
    to: c.x + c.width,
    at,
    value: c.width,
    origin: c.origin,
  }));
  return pieces;
}

export function elevation(kitchen: Kitchen): Shape[] {
  const { floor, wall } = place(kitchen);
  const all = [...floor, ...wall];
  const out: Shape[] = [];
  const end = Math.max(length(floor), length(wall), kitchen.wallLength?.value ?? 0);
  out.push({ kind: "line", x1: -100, y1: 0, x2: end + 100, y2: 0, thick: true });
  const front = tint(kitchen.materials.front);
  for (const c of all) {
    out.push({ kind: "rect", x: c.x, y: c.z, w: c.width, h: c.height, id: c.id, thick: true });
    out.push(...fronts(c, front));
    if (typeOf(c.type).appliance === "sink")
      out.push({
        kind: "line",
        x1: c.x + c.width / 2,
        y1: PACK.plinth + PACK.carcass + PACK.worktop,
        x2: c.x + c.width / 2,
        y2: 1180,
        thick: true,
      });
    if (typeOf(c.type).mount !== "wall") out.push({ kind: "rect", x: c.x, y: 0, w: c.width, h: PACK.plinth });
  }
  for (const run of worktops(floor))
    out.push({
      kind: "rect",
      x: run.x,
      y: PACK.plinth + PACK.carcass,
      w: run.w,
      h: PACK.worktop,
      fill: tint(kitchen.materials.worktop),
      thick: true,
    });
  out.push(...chain(floor, -180));
  if (floor.length)
    out.push({
      kind: "dimension",
      from: 0,
      to: length(floor),
      at: -380,
      value: length(floor),
      origin: weakest(floor.map((c) => c.origin)),
    });
  if (kitchen.wallLength)
    out.push({
      kind: "dimension",
      from: 0,
      to: kitchen.wallLength.value,
      at: -580,
      value: kitchen.wallLength.value,
      origin: kitchen.wallLength.origin,
    });
  out.push(...chain(wall, Math.max(...wall.map((c) => c.z + c.height), 0) + 180));
  const heights: [number, number][] = [
    [0, PACK.plinth],
    [PACK.plinth, PACK.plinth + PACK.carcass],
    [PACK.plinth + PACK.carcass, PACK.plinth + PACK.carcass + PACK.worktop],
  ];
  if (wall.length)
    heights.push(
      [PACK.plinth + PACK.carcass + PACK.worktop, PACK.wallBottom],
      [PACK.wallBottom, PACK.wallBottom + PACK.carcass],
    );
  for (const [from, to] of floor.length ? heights : [])
    out.push({ kind: "dimension", vertical: true, from, to, at: -180, value: to - from, origin: "estimated" });
  return out;
}

export function topView(kitchen: Kitchen): Shape[] {
  const { floor, wall } = place(kitchen);
  const end = Math.max(length(floor), length(wall), kitchen.wallLength?.value ?? 0);
  const out: Shape[] = [{ kind: "line", x1: -100, y1: 0, x2: end + 100, y2: 0, thick: true }];
  for (const c of floor) {
    out.push({ kind: "rect", x: c.x, y: -c.depth, w: c.width, h: c.depth, id: c.id });
    out.push({ kind: "text", x: c.x + c.width / 2, y: -c.depth / 2, text: typeOf(c.type).code.toUpperCase() });
    const appliance = typeOf(c.type).appliance;
    if (appliance === "sink")
      out.push({ kind: "rect", x: c.x + c.width * 0.15, y: -c.depth + 100, w: c.width * 0.7, h: c.depth - 220 });
    if (appliance === "hob")
      out.push({
        kind: "rect",
        x: c.x + c.width * 0.2,
        y: -c.depth + 80,
        w: c.width * 0.6,
        h: c.depth - 160,
        dash: true,
      });
  }
  for (const c of wall) out.push({ kind: "rect", x: c.x, y: -c.depth, w: c.width, h: c.depth, dash: true, id: c.id });
  for (const run of worktops(floor)) out.push({ kind: "rect", x: run.x, y: -620, w: run.w, h: 620, thick: true });
  out.push(...chain(floor, -820));
  return out;
}

export type Issue = { text: string; cabinet?: string };

/** What a planner should look at before handing out the sheet. Nothing is blocked. */
export function issues(kitchen: Kitchen): Issue[] {
  const { floor, wall } = place(kitchen);
  const out: Issue[] = [];
  const limit = kitchen.wallLength?.value;
  if (!limit && floor.length) out.push({ text: "Wandlänge fehlt, nichts lässt sich gegenprüfen." });
  for (const [row, name] of [
    [floor, "Untere Zeile"],
    [wall, "Obere Zeile"],
  ] as const) {
    const over = limit ? length(row) - limit : 0;
    if (over > 0) out.push({ text: `${name} ist ${over} mm länger als die Wand.`, cabinet: row[row.length - 1]?.id });
  }
  for (const up of wall) {
    const tall = floor.find((c) => typeOf(c.type).mount === "tall" && up.x < c.x + c.width && c.x < up.x + up.width);
    if (tall)
      out.push({ text: `${typeOf(up.type).name} überschneidet den ${typeOf(tall.type).name}.`, cabinet: up.id });
  }
  for (const c of [...floor, ...wall])
    if (!WIDTHS.includes(c.width))
      out.push({ text: `${typeOf(c.type).name}: ${c.width} mm ist keine Rasterbreite.`, cabinet: c.id });
  const estimated = [...floor, ...wall].filter((c) => c.origin === "estimated").length;
  if (estimated) out.push({ text: `${estimated} Breiten sind noch geschätzt.` });
  return out;
}

const area = (a: number, b: number) => (a * b) / 1_000_000;
const round = (value: number) => Math.round(value * 100) / 100;

/** Rough quantities for the preliminary price talk, not a cutting list. */
export function quantities(kitchen: Kitchen): Piece[] {
  const { floor, wall } = place(kitchen);
  let carcass = 0;
  let front = 0;
  let drawers = 0;
  let doors = 0;
  for (const c of [...floor, ...wall]) {
    const type = typeOf(c.type);
    carcass += 2 * area(c.depth, c.height) + 2 * area(c.width, c.depth) + area(c.width, c.height);
    if (type.fronts !== "open") front += area(c.width, c.height);
    if (type.fronts === "drawers") drawers += c.count ?? type.count ?? 3;
    if (type.fronts === "door" || type.fronts === "split" || type.fronts === "tower")
      doors += (c.width >= PACK.pairFrom ? 2 : 1) * (type.fronts === "split" ? 2 : 1);
  }
  const tops = worktops(floor).reduce((sum, run) => sum + run.w, 0);
  const lines: [string, number, string, string][] = [
    [`Korpusplatte ${material(kitchen.materials.carcass)}`, round(carcass), "m²", "carcass"],
    [`Frontfläche ${material(kitchen.materials.front)}`, round(front), "m²", "front"],
    [`Arbeitsplatte ${material(kitchen.materials.worktop)}`, round(tops / 1000), "m", "worktop"],
    ["Sockel", round(floor.reduce((sum, c) => sum + c.width, 0) / 1000), "m", "plinth"],
    ["Schubkästen", drawers, "Stk", "drawers"],
    ["Drehtüren", doors, "Stk", "doors"],
    ["Korpusse", floor.length + wall.length, "Stk", "cabinets"],
  ];
  const appliances = [...floor, ...wall]
    .map((c) => typeOf(c.type))
    .filter((t) => t.appliance || t.id === "dishwasher" || t.id === "fridge" || t.id === "hood")
    .map((t) => t.name);
  for (const name of new Set(appliances))
    lines.push([`Gerät: ${name}`, appliances.filter((a) => a === name).length, "Stk", name]);
  return lines
    .filter(([, amount]) => amount > 0)
    .map(([title, amount, unit, id]) => ({ id, title, amount, unit, values: [], origin: "Draws, Vorplanung" }));
}
