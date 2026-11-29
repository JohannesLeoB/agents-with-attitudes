import { useEffect, useRef, useState } from "react";
import { Rail, Toast } from "../chrome";
import type { LaneControl, Pane, Side } from "../core/area";
import { dismiss, useNotices } from "../core/notices";
import { createStore } from "../core/store";
import { token } from "../core/token";
import "./frame.css";

const SIDES: Side[] = ["left", "center", "right"];

type Layout = { left: number; right: number; folded: Record<Side, boolean> };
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

/** Three lanes with drag handles. Widths and folding are remembered per area; every measure is a token. */
export function Frame({ area, pane }: { area: string; pane: Pane }) {
  const FOLDED = token("--size-foldedWidth");
  const REST = token("--size-laneRestWidth");
  const MIN = token("--size-middleMinimumWidth");
  const GAP = token("--size-gutter");
  const EDGE = token("--size-edge");
  const SNAP = token("--size-foldThreshold");
  const STEP = token("--size-laneShiftStep");
  const open: Layout = { left: REST, right: REST, folded: { left: false, center: false, right: false } };
  const saved = layouts.use().areas[area] ?? open;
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
  const narrowest = (side: "left" | "right") => token(side === "left" ? "--size-laneMinimumLeft" : "--size-laneMinimumRight");
  const centerNeeds = folded.center ? FOLDED : MIN;
  if (left + right + centerNeeds > room && !folded.right) right = Math.max(narrowest("right"), room - left - centerNeeds);
  if (left + right + centerNeeds > room && !folded.left) left = Math.max(narrowest("left"), room - right - centerNeeds);
  const columns = folded.center ? `${left}px ${FOLDED}px minmax(0, 1fr)` : `${left}px minmax(0, 1fr) ${right}px`;

  const resize = (side: "left" | "right", width: number) => {
    const max = room - (side === "left" ? right : left) - MIN;
    change({ [side]: Math.max(narrowest(side), Math.min(max, width)), folded: { ...folded, [side]: false } });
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
      onDoubleClick={() => resize(side, REST)}
      onKeyDown={(event) => {
        const step = event.key === "ArrowLeft" ? -STEP : event.key === "ArrowRight" ? STEP : 0;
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
  const stack = useRef<HTMLDivElement>(null);
  // The newest notice sits at the bottom of the stack; a stack taller than the window scrolls there.
  useEffect(() => void stack.current?.scrollTo({ top: stack.current.scrollHeight }), [notices]);
  return (
    <div className="toasts" ref={stack}>
      {notices.map((notice) => (
        <Toast
          key={notice.ids[0]}
          text={notice.text}
          count={notice.count}
          action={notice.undo || notice.fail ? notice.action : undefined}
          onAction={() => {
            notice.undo?.();
            // A failure is closed with all it stands for; an undo takes back the newest step only.
            (notice.fail ? notice.ids : [notice.id]).forEach(dismiss);
          }}
        />
      ))}
    </div>
  );
}
