import { useEffect, useLayoutEffect, useRef, useState, type MouseEvent as ReactMouseEvent, type PointerEvent as ReactPointerEvent } from "react";
import { CommandMenu, cx, Rail, showMenu, Toast, type MenuEntry } from "../chrome";
import type { LaneControl, Listed, Pane, Side } from "../core/area";
import { dismiss, useNotices } from "../core/notices";
import { createStore, go, place as stage } from "../core/store";
import { connections } from "../core/connectors";
import { data as assistantData, running, view as assistantView } from "../areas/assistant/model";
import { fold, token } from "../core/format";
import { t } from "../core/texts";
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
  const FOLDED = token("--size-56");
  const REST = 5 * FOLDED; // five raster steps, the same as --raster-laneRest
  const MIN = REST;
  const GAP = token("--size-12");
  const EDGE = token("--size-16");
  const SNAP = token("--size-112");
  const STEP = token("--size-8");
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

type Place = { x: number | null; y: number | null; dock: "left" | "right" | null };
/** Where the blob stands: at home (the corner above the first lane) until it is dragged; docked to a side edge when it was let go there. */
export const blobPlace = createStore("blob", { x: null, y: null, dock: null } as Place);
/** An answer arrived while the assistant was not in sight: the blob carries a dot until it is looked at. */
const unseen = createStore("blobUnseen", { answer: false }, false);

/** The blob: wakes near the pointer and widens, its eyes follow the pointer, it can be dragged and docked to a side, it carries a dot for news and a ring while something syncs. Click opens the areas, a double click the assistant. */
export function Blob({ areas, current, onSearch, onAssistant }: { areas: Listed[]; current: string; onSearch: () => void; onAssistant: () => void }) {
  const AWAKE = 2 * token("--size-56") + token("--size-12"); // folded lane + gap + folded lane
  const LANE = 5 * token("--size-56"); // a lane at rest
  const FACE = token("--size-28");
  const INSET = (token("--size-44") - FACE) / 2; // the corner inset, as in base.css
  const GAP = token("--size-8");
  const EDGE = token("--size-16");
  const NEAR = token("--size-112"); // the pointer this close wakes it
  const FOLLOW = token("--size-200"); // eyes follow within this reach
  const RAMP = token("--size-56");
  const TRAVEL_X = token("--size-4");
  const TRAVEL_Y = token("--size-2");
  const MOVED = token("--size-4"); // a press that moves less is a click
  const DOCK = token("--size-8"); // let go this close to a side edge, it docks
  const REST = token("--size-56");
  const DOCKED = token("--size-20");
  const DOUBLE = token("--motion-duration-expand");

  const place = blobPlace.use();
  const [awake, setAwake] = useState(false);
  const [look, setLook] = useState({ x: 0, y: 0 });
  const [drag, setDrag] = useState<{ x: number; y: number } | null>(null);
  const [hover, setHover] = useState(false);
  const [needed, setNeeded] = useState(0);
  const box = useRef<HTMLButtonElement>(null);
  const label = useRef<HTMLSpanElement>(null);
  const press = useRef<{ id: number; dx: number; dy: number; x: number; y: number; moved: boolean } | null>(null);
  const timer = useRef<number | undefined>(undefined);
  const suppress = useRef(false);
  const title = areas.find((area) => area.id === current)?.title ?? "";

  const thread = assistantData.use();
  const answering = running(thread.threads[assistantView.get().current]) || Object.values(thread.threads).some(running);
  const syncing = connections.use().busy.length > 0 || answering;
  const failed = useNotices().some((notice) => notice.fail);
  const news = unseen.use().answer;
  const open = assistantView.use().panel;
  const here = stage.use().area;

  // An answer that ends out of sight leaves a dot; looking at the assistant takes it away.
  const was = useRef(answering);
  useEffect(() => {
    if (was.current && !answering && !open && here !== "assistant") unseen.set({ answer: true });
    was.current = answering;
  }, [answering, open, here]);
  useEffect(() => {
    if (open || here === "assistant") unseen.set({ answer: false });
  }, [open, here]);

  // The widest the label needs: the awake width when the name fits, else the width of a lane.
  useLayoutEffect(() => setNeeded(label.current ? label.current.scrollWidth : 0), [title]);
  const fits = 2 * INSET + FACE + GAP + needed <= AWAKE;
  const awakeWidth = fits ? AWAKE : LANE;

  const docked = place.dock !== null && !drag;
  const wide = awake && !docked && !drag;
  const width = docked ? (hover ? REST : DOCKED) : wide ? awakeWidth : REST;
  const home = { x: EDGE, y: EDGE };
  const at = drag ?? { x: place.x ?? home.x, y: place.y ?? home.y };
  const left = docked ? (place.dock === "left" ? 0 : innerWidth - width) : Math.max(0, Math.min(innerWidth - width, at.x));
  const top = Math.max(0, Math.min(innerHeight - token("--size-44"), at.y));

  // Near the pointer it wakes; its eyes look at the pointer.
  useEffect(() => {
    const move = (event: PointerEvent) => {
      const rect = box.current?.getBoundingClientRect();
      if (!rect || press.current) return;
      const cx = rect.left + FACE / 2 + INSET;
      const cy = rect.top + rect.height / 2;
      const dx = event.clientX - cx;
      const dy = event.clientY - cy;
      const distance = Math.hypot(dx, dy);
      setAwake(distance < NEAR);
      const reach = distance < FOLLOW ? Math.min(1, distance / RAMP) : 0;
      const angle = Math.atan2(dy, dx);
      setLook({ x: Math.cos(angle) * TRAVEL_X * reach, y: Math.sin(angle) * TRAVEL_Y * reach });
    };
    const leave = () => setAwake(false);
    addEventListener("pointermove", move, { passive: true });
    document.documentElement.addEventListener("pointerleave", leave);
    return () => {
      removeEventListener("pointermove", move);
      document.documentElement.removeEventListener("pointerleave", leave);
    };
  }, [FACE, INSET, NEAR, FOLLOW, RAMP, TRAVEL_X, TRAVEL_Y]);

  const entry = (area: Listed, index: number): MenuEntry => ({
    label: area.title,
    checked: area.id === current,
    hint: area.id === "settings" ? "⌘," : `⌘${index + 1}`,
    run: () => go(area.id),
  });
  const entries: MenuEntry[] = [];
  areas.forEach((area, index) => {
    if (index && areas[index - 1].group !== area.group) entries.push("separator");
    entries.push(entry(area, index));
  });
  entries.push("separator", { label: t("assistant.panel.toggle"), hint: "⌘J", run: onAssistant }, { label: t("shell.search.go"), hint: "⌘K", run: onSearch });

  const down = (event: ReactPointerEvent<HTMLButtonElement>) => {
    if (event.button !== 0) return;
    const rect = event.currentTarget.getBoundingClientRect();
    press.current = { id: event.pointerId, dx: event.clientX - rect.left, dy: event.clientY - rect.top, x: event.clientX, y: event.clientY, moved: false };
    event.currentTarget.setPointerCapture(event.pointerId);
  };
  const moveTo = (event: ReactPointerEvent<HTMLButtonElement>) => {
    const held = press.current;
    if (!held || held.id !== event.pointerId) return;
    if (!held.moved && Math.hypot(event.clientX - held.x, event.clientY - held.y) < MOVED) return;
    held.moved = true;
    setAwake(false);
    setDrag({ x: event.clientX - held.dx, y: event.clientY - held.dy });
  };
  const up = (event: ReactPointerEvent<HTMLButtonElement>) => {
    const held = press.current;
    if (!held || held.id !== event.pointerId) return;
    press.current = null;
    if (!held.moved) return;
    // Let go: close to a side edge it docks there, anywhere else it stays where it is.
    const x = event.clientX - held.dx;
    const y = event.clientY - held.dy;
    const dock = x < DOCK ? "left" : x + REST > innerWidth - DOCK ? "right" : null;
    blobPlace.set({ x: dock ? null : x, y: Math.max(0, Math.min(innerHeight - token("--size-44"), y)), dock });
    setDrag(null);
    // The click that follows a drag is no click.
    suppress.current = true;
    window.setTimeout(() => (suppress.current = false));
  };
  const click = (event: ReactMouseEvent<HTMLButtonElement>) => {
    if (suppress.current) return;
    if (event.detail >= 2) {
      window.clearTimeout(timer.current);
      timer.current = undefined;
      onAssistant();
      return;
    }
    // The menu waits one beat for a second click: a double click is the assistant.
    const target = event.currentTarget;
    const rect = target.getBoundingClientRect();
    window.clearTimeout(timer.current);
    timer.current = window.setTimeout(() => {
      timer.current = undefined;
      const synthetic = { type: "click", preventDefault() {}, stopPropagation() {}, currentTarget: { getBoundingClientRect: () => rect } } as unknown as ReactMouseEvent;
      showMenu(synthetic, entries);
    }, DOUBLE);
  };

  const mood = failed ? "failed" : answering ? "working" : news ? "notice" : "";
  const eyes = mood === "working" ? { x: 0, y: TRAVEL_X } : mood === "notice" ? { x: TRAVEL_X, y: -TRAVEL_Y } : mood === "failed" ? { x: 0, y: TRAVEL_X } : look;
  const dot = !docked && (failed || news);

  return (
    <button
      ref={box}
      className={cx("blob", (wide || open) && "awake", docked && `docked ${place.dock}`, !!drag && "dragging", syncing && "syncing", mood)}
      style={{ left, top, width, ["--look-x" as string]: `${eyes.x}px`, ["--look-y" as string]: `${eyes.y}px` }}
      title={t("shell.blob.areas")}
      aria-label={t("shell.blob.areas")}
      onPointerDown={down}
      onPointerMove={moveTo}
      onPointerUp={up}
      onPointerEnter={() => setHover(true)}
      onPointerLeave={() => setHover(false)}
      onClick={click}
    >
      <span className="face">
        <em>
          <i />
          <i />
        </em>
      </span>
      <span className="name" ref={label}>
        {title}
      </span>
      {dot && <b className={cx("dot", failed && "signal")} />}
    </button>
  );
}

export const Avatar = ({ code, onClick }: { code: string; onClick: () => void }) => (
  <button className="avatar" title={t("shell.avatar.profile")} aria-label={t("shell.avatar.profile")} onClick={onClick}>
    <span>{code}</span>
  </button>
);

/** One search over everything; every area answers for itself. */
export function Search({ areas, close }: { areas: Listed[]; close: () => void }) {
  const [needle, setNeedle] = useState("");
  const groups = areas.map((area) => {
    const named = needle && fold(area.title).includes(fold(needle));
    const hits = needle.trim() ? (area.search?.(needle) ?? []) : [];
    const jump = !needle || named ? [{ id: area.id, title: area.title, detail: t("shell.search.area"), open: () => {} }] : [];
    return {
      heading: needle ? area.title : undefined,
      items: [...jump, ...hits].map((hit) => ({
        id: `${area.id}:${hit.id}`,
        icon: area.icon,
        label: hit.title,
        detail: needle ? hit.detail : undefined,
        run: () => {
          go(area.id);
          hit.open();
        },
      })),
    };
  });
  return (
    <CommandMenu
      groups={groups}
      query={needle}
      onQuery={setNeedle}
      placeholder={t("shell.search.go")}
      empty={t("shell.search.none")}
      selectHint={t("shell.search.select")}
      onClose={close}
    />
  );
}
