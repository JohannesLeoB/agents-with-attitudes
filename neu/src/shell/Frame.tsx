import { useEffect, useState } from "react";
import { Rail } from "../chrome/lane";
import type { LaneControl, Pane, Side } from "../core/area";
import { dismiss, useNotices } from "../core/notices";
import { createStore } from "../core/store";
import "./frame.css";

const FOLDED = 56;
const MIN = 280;
const GAP = 12;
const EDGE = 16;
const SNAP = 112;
const SIDES: Side[] = ["left", "center", "right"];

type Layout = { left: number; right: number; folded: Record<Side, boolean> };
const open: Layout = { left: MIN, right: MIN, folded: { left: false, center: false, right: false } };
export const layouts = createStore("lanes", { areas: {} as Record<string, Layout> });

function useWindowWidth() {
  const [width, setWidth] = useState(innerWidth);
  useEffect(() => {
    const resize = () => setWidth(innerWidth);
    addEventListener("resize", resize);
    return () => removeEventListener("resize", resize);
  }, []);
  return width;
}

/** Three lanes with drag handles. Widths and folding are remembered per area. */
export function Frame({ area, pane, wide }: { area: string; pane: Pane; wide?: number }) {
  const saved = layouts.use().areas[area] ?? (wide ? { ...open, right: wide } : open);
  const { folded } = saved;
  const room = useWindowWidth() - 2 * EDGE - 2 * GAP;
  const [dragging, setDragging] = useState<"left" | "right" | null>(null);

  const change = (next: Partial<Layout>) =>
    layouts.set((state) => ({ areas: { ...state.areas, [area]: { ...saved, ...next } } }));
  const fold = (side: Side, value: boolean) => change({ folded: { ...folded, [side]: value } });
  const soloed = folded.left && folded.right && !folded.center;
  const control = (side: Side): LaneControl => ({
    fold: () => fold(side, true),
    soloed,
    solo: () => change({ folded: { left: !soloed, center: false, right: !soloed } }),
  });

  let left = folded.left ? FOLDED : saved.left;
  let right = folded.right ? FOLDED : saved.right;
  const centerNeeds = folded.center ? FOLDED : MIN;
  if (left + right + centerNeeds > room && !folded.right) right = Math.max(MIN, room - left - centerNeeds);
  if (left + right + centerNeeds > room && !folded.left) left = Math.max(MIN, room - right - centerNeeds);
  const columns = folded.center ? `${left}px ${FOLDED}px minmax(0, 1fr)` : `${left}px minmax(0, 1fr) ${right}px`;

  const resize = (side: "left" | "right", width: number) => {
    const max = room - (side === "left" ? right : left) - MIN;
    change({ [side]: Math.max(MIN, Math.min(max, width)), folded: { ...folded, [side]: false } });
  };

  const handle = (side: "left" | "right", at: number) => (
    <div
      className={dragging === side ? "handle active" : "handle"}
      style={{ left: at }}
      role="separator"
      aria-orientation="vertical"
      tabIndex={0}
      onPointerDown={(event) => {
        event.currentTarget.setPointerCapture(event.pointerId);
        setDragging(side);
      }}
      onPointerMove={(event) => {
        if (dragging !== side) return;
        const width = (side === "left" ? event.clientX : innerWidth - event.clientX) - EDGE - GAP / 2;
        if (width < SNAP) fold(side, true);
        else resize(side, width);
      }}
      onPointerUp={() => setDragging(null)}
      onDoubleClick={() => resize(side, MIN)}
      onKeyDown={(event) => {
        const step = event.key === "ArrowLeft" ? -8 : event.key === "ArrowRight" ? 8 : 0;
        if (step) resize(side, saved[side] + (side === "left" ? step : -step));
      }}
    >
      <i />
    </div>
  );

  return (
    <main className="frame" style={{ gridTemplateColumns: columns }}>
      {SIDES.map((side) =>
        folded[side] ? (
          <Rail key={side} name={pane.names[side]} marks={pane.marks[side]} onOpen={() => fold(side, false)} />
        ) : (
          <div key={side} className="slot" data-side={side}>
            {pane.render(side, control(side))}
          </div>
        ),
      )}
      {!folded.left && handle("left", EDGE + left)}
      {!folded.right && !folded.center && handle("right", EDGE + GAP + room - right)}
      <Notices />
    </main>
  );
}

function Notices() {
  const notices = useNotices();
  return (
    <div className="toasts" role="status">
      {notices.map((notice) => (
        <div key={notice.id} className="toast">
          {notice.text}
          {notice.undo && (
            <button
              onClick={() => {
                notice.undo!();
                dismiss(notice.id);
              }}
            >
              {notice.action}
            </button>
          )}
        </div>
      ))}
    </div>
  );
}
