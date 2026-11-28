import type { Origin } from "./model";

/** A drawing is a list of shapes in millimetres, y pointing up. Screen and PDF read the same list. */
export type Shape =
  | {
      kind: "rect";
      x: number;
      y: number;
      w: number;
      h: number;
      fill?: string;
      dash?: boolean;
      id?: string;
      thick?: boolean;
    }
  | { kind: "line"; x1: number; y1: number; x2: number; y2: number; dash?: boolean; thick?: boolean }
  | { kind: "text"; x: number; y: number; text: string; size?: "label" | "title" }
  | { kind: "dimension"; from: number; to: number; at: number; vertical?: boolean; value: number; origin: Origin };

export type Bounds = { x: number; y: number; w: number; h: number };

export function bounds(shapes: Shape[]): Bounds {
  const xs: number[] = [];
  const ys: number[] = [];
  for (const s of shapes) {
    if (s.kind === "rect") {
      xs.push(s.x, s.x + s.w);
      ys.push(s.y, s.y + s.h);
    } else if (s.kind === "line") {
      xs.push(s.x1, s.x2);
      ys.push(s.y1, s.y2);
    } else if (s.kind === "dimension") {
      (s.vertical ? ys : xs).push(s.from, s.to);
      (s.vertical ? xs : ys).push(s.at - 110, s.at + 110);
    } else {
      xs.push(s.x);
      ys.push(s.y);
    }
  }
  if (!xs.length) return { x: 0, y: 0, w: 1000, h: 1000 };
  const x = Math.min(...xs);
  const y = Math.min(...ys);
  return { x, y, w: Math.max(...xs) - x, h: Math.max(...ys) - y };
}
