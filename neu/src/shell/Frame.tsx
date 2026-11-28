import { ReactNode, useEffect, useState } from "react";
import { Icon } from "../chrome/basics";
import { Rail } from "../chrome/lane";
import { createStore, dismiss, useToasts } from "./store";

export type Side = "left" | "center" | "right";
export type LaneControl = { fold: () => void; solo: () => void; soloed: boolean };
export type Pane = {
  names: Record<Side, string>;
  render: (side: Side, control: LaneControl) => ReactNode;
  marks: Record<Side, { id: string; icon: Icon; help: string; on?: boolean; run: () => void }[]>;
};

const FOLDED = 56, MIN = 280, GAP = 12, EDGE = 16, SNAP = 112;
const layout = createStore("lanes", { left: 280, right: 280, folded: { left: false, center: false, right: false } });

function useWidth() {
  const [width, setWidth] = useState(innerWidth);
  useEffect(() => {
    const resize = () => setWidth(innerWidth);
    addEventListener("resize", resize);
    return () => removeEventListener("resize", resize);
  }, []);
  return width;
}

export function Frame({ pane }: { pane: Pane }) {
  const { left, right, folded } = layout.use();
  const room = useWidth() - 2 * EDGE - 2 * GAP;
  const toasts = useToasts();
  const [dragging, setDragging] = useState<"left" | "right" | null>(null);

  const fold = (side: Side, value: boolean) => layout.set(s => ({ folded: { ...s.folded, [side]: value } }));
  const soloed = folded.left && folded.right && !folded.center;
  const control = (side: Side): LaneControl => ({
    fold: () => fold(side, true),
    soloed,
    solo: () => layout.set({ folded: { left: !soloed, center: false, right: !soloed } }),
  });

  let l = folded.left ? FOLDED : left, r = folded.right ? FOLDED : right;
  const need = folded.center ? FOLDED : MIN;
  const over = l + r + need - room;
  if (over > 0 && !folded.right) r = Math.max(MIN, r - over);
  if (l + r + need > room && !folded.left) l = Math.max(MIN, room - r - need);
  const columns = folded.center ? `${l}px ${FOLDED}px minmax(0, 1fr)` : `${l}px minmax(0, 1fr) ${r}px`;

  const handle = (side: "left" | "right", at: number) => (
    <div className={dragging === side ? "handle active" : "handle"} style={{ left: at }} role="separator" aria-orientation="vertical" tabIndex={0}
         onPointerDown={e => { e.currentTarget.setPointerCapture(e.pointerId); setDragging(side); }}
         onPointerMove={e => {
           if (dragging !== side) return;
           const raw = side === "left" ? e.clientX - EDGE - GAP / 2 : innerWidth - e.clientX - EDGE - GAP / 2;
           if (raw < SNAP) return fold(side, true);
           const max = room - (side === "left" ? r : l) - MIN;
           layout.set(s => ({ [side]: Math.max(MIN, Math.min(max, raw)), folded: { ...s.folded, [side]: false } }));
         }}
         onPointerUp={() => setDragging(null)}
         onDoubleClick={() => layout.set({ [side]: MIN })}
         onKeyDown={e => {
           const step = e.key === "ArrowLeft" ? -8 : e.key === "ArrowRight" ? 8 : 0;
           if (step) layout.set(s => ({ [side]: Math.max(MIN, s[side] + (side === "left" ? step : -step)) }));
         }}><i /></div>
  );

  const sides: Side[] = ["left", "center", "right"];
  return (
    <main className="frame" style={{ gridTemplateColumns: columns }}>
      {sides.map(side => folded[side]
        ? <Rail key={side} name={pane.names[side]} marks={pane.marks[side]} onOpen={() => fold(side, false)} />
        : <div key={side} className="slot">
            {pane.render(side, control(side))}
            {side === "center" && <div className="toasts">{toasts.map(x =>
              <div key={x.id} className="toast">{x.text}{x.undo && <button onClick={() => { x.undo!(); dismiss(x.id); }}>{x.action}</button>}</div>)}</div>}
          </div>)}
      {!folded.left && handle("left", EDGE + l)}
      {!folded.right && !folded.center && handle("right", EDGE + 2 * GAP + room - r - GAP)}
    </main>
  );
}
