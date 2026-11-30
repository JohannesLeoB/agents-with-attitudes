import { useEffect, useLayoutEffect, useRef, useState, type KeyboardEvent as ReactKeyboardEvent, type PointerEvent as ReactPointerEvent } from "react";
import { cx, Glyph, OrbFace, type OrbMood } from "../chrome";
import type { Listed } from "../core/area";
import { connections } from "../core/connectors";
import { useNotices } from "../core/notices";
import { fold, token } from "../core/format";
import { createStore, go, place as stage } from "../core/store";
import { t } from "../core/texts";
import { data as assistantData, running, view as assistantView } from "../areas/assistant/model";
import { settings } from "../areas/settings/model";
import "./blob.css";

/** Where the blob stands: at home above the first lane, or docked to a side edge at a height. */
type Edge = "top" | "leading" | "trailing";
export const blobPlace = createStore("blobPlace", { edge: "top" as Edge, offset: 0 });
/** An answer arrived while the assistant was not in sight: the blob carries a dot until it is looked at. */
const unseen = createStore("blobUnseen", { answer: false }, false);

/** What the blob feels: it follows the pointer, the assistant, news and failures. */
type Mood = "rest" | "sleep" | "awake" | "listening" | "working" | "answering" | "done" | "failed" | "notice";
type Eyes = "open" | "shut" | "wide" | "joy" | "low";
const EYES: Record<Mood, Eyes> = { rest: "shut", sleep: "shut", awake: "open", working: "open", notice: "open", listening: "wide", answering: "wide", done: "joy", failed: "low" };
const ORB: Record<Mood, OrbMood> = { rest: "open", working: "open", notice: "open", sleep: "sleep", awake: "curious", listening: "curious", answering: "listen", done: "joy", failed: "low" };

/** A drop slows down on its own: how far it still flies is its speed times this (seconds), as the Swift app's 0.998 deceleration. */
const PROJECTION = 0.998 / (1 - 0.998) / 1000;
const FRAME = 16;

type Sample = { x: number; y: number; time: number };

/** The blob: wakes near the pointer and widens, its eyes follow the pointer, it can be dragged and docked to a side, it carries a dot for news and a ring while something syncs.
 *  Click opens the areas out of its own shape, a double click the assistant. */
export function Blob({ areas, current, onSearch, onAssistant }: { areas: Listed[]; current: string; onSearch: () => void; onAssistant: () => void }) {
  const HEIGHT = token("--size-44");
  const REST = token("--size-56");
  const AWAKE = 2 * REST + token("--size-12"); // folded lane + gap + folded lane
  const PANEL = 5 * REST; // a lane at rest
  const FACE = token("--size-28");
  const INSET = (HEIGHT - FACE) / 2;
  const GAP = token("--size-8");
  const EDGE = token("--size-16");
  const STRIP = EDGE + HEIGHT + token("--size-12"); // the lanes start under this line
  const WAKE = token("--size-212"); // the pointer this close wakes it
  const FOLLOW = token("--size-200"); // the eyes follow within this reach
  const RAMP = token("--size-40");
  const TRAVEL = token("--size-2");
  const THRESHOLD = token("--size-4"); // a press that moves less is a click
  const DOCK = token("--size-36"); // what shows of a docked blob
  const GROW = token("--size-4"); // and how much it grows under the pointer
  const HOME = token("--size-200"); // dropped this close to home, it goes home
  const FLING = token("--size-900"); // a pointer faster than this (px per second) is flying by, not coming
  const FLING_MIN = token("--size-48");
  const MENU_MIN = token("--size-168");
  const MENU_EDGE = token("--size-8");
  const HOLD = token("--motion-duration-toast");
  const SAMPLES = token("--count-blobReleaseSamples");
  const NAP = 20 * token("--motion-duration-blobBlinkInterval"); // resting this long it falls asleep

  const place = blobPlace.use();
  const [awake, setAwake] = useState(false);
  const [look, setLook] = useState({ x: 0, y: 0 });
  const [held, setHeld] = useState<{ x: number; y: number } | null>(null);
  const [stretch, setStretch] = useState({ angle: 0, amount: 0 });
  const [pressing, setPressing] = useState(false);
  const [hover, setHover] = useState(false);
  const [needed, setNeeded] = useState(0);
  const [menu, setMenu] = useState(false);
  const [query, setQuery] = useState("");
  const [hot, setHot] = useState(-1);
  const [flash, setFlash] = useState<Mood | null>(null);
  const [sleeping, setSleeping] = useState(false);
  const [active, setActive] = useState(() => document.hasFocus());
  const [winking, setWinking] = useState(false);
  const [size, setSize] = useState({ w: innerWidth, h: innerHeight });
  const box = useRef<HTMLDivElement>(null);
  const label = useRef<HTMLSpanElement>(null);
  const press = useRef<{ id: number; sx: number; sy: number; ox: number; oy: number; moved: boolean; samples: Sample[] } | null>(null);
  const pointer = useRef<Sample | null>(null);
  const search = useRef<HTMLInputElement>(null);
  const tapped = useRef(0);

  const open = assistantView.use().panel;
  const here = stage.use().area;
  const face = settings.use().assistantFace;
  const threads = assistantData.use().threads;
  const answering = Object.values(threads).some(running);
  const busy = connections.use().busy.length > 0 || answering;
  const failed = useNotices().some((notice) => notice.fail);
  const news = unseen.use().answer;
  const title = areas.find((area) => area.id === current)?.title ?? "";
  const orbFace = open && face === "orb";

  useEffect(() => {
    const resize = () => setSize({ w: innerWidth, h: innerHeight });
    const on = () => setActive(true);
    const off = () => setActive(false);
    addEventListener("resize", resize);
    addEventListener("focus", on);
    addEventListener("blur", off);
    return () => {
      removeEventListener("resize", resize);
      removeEventListener("focus", on);
      removeEventListener("blur", off);
    };
  }, []);

  // An answer that ends: a hop when it went well, a shake when it did not; the mood stays a moment. Out of sight it also leaves a dot.
  const was = useRef(answering);
  useEffect(() => {
    if (was.current && !answering) {
      const last = Object.values(threads).flatMap((thread) => thread.turns).at(-1);
      setFlash(last?.status === "failed" ? "failed" : "done");
      if (!open && here !== "assistant") unseen.set({ answer: true });
    }
    was.current = answering;
  }, [answering, threads, open, here]);
  useEffect(() => {
    if (!flash) return;
    const timer = window.setTimeout(() => setFlash(null), HOLD);
    return () => window.clearTimeout(timer);
  }, [flash, HOLD]);
  useEffect(() => {
    if (open || here === "assistant") unseen.set({ answer: false });
  }, [open, here]);

  const mood: Mood = (() => {
    if (flash) return flash;
    if (answering) return "working";
    if (news && !menu && place.edge === "top") return "notice";
    if (open) return "listening";
    if (awake || menu || pressing) return "awake";
    return sleeping ? "sleep" : "rest";
  })();

  // Resting long enough, it falls asleep; anything else wakes it.
  const resting = !awake && !menu && !pressing && !open && !answering && !flash && !news;
  useEffect(() => {
    setSleeping(false);
    if (!resting) return;
    const timer = window.setTimeout(() => setSleeping(true), NAP);
    return () => window.clearTimeout(timer);
  }, [resting, NAP]);

  // The widest the label needs: the awake width when the name fits, else the width of a lane.
  const name = orbFace ? t("shell.blobFace.assistant") : title;
  useLayoutEffect(() => setNeeded(label.current ? label.current.scrollWidth : 0), [name]);
  const awakeWidth = Math.ceil(INSET + FACE + GAP + needed + token("--size-20") + token("--size-2")) <= AWAKE ? AWAKE : PANEL;

  const docked = place.edge !== "top" && !menu && !held && !open;
  const width = menu || open ? PANEL : docked ? DOCK + (hover ? GROW : 0) : awake || (!docked && pressing) ? awakeWidth : REST;
  const clampY = (y: number) => Math.min(size.h - HEIGHT - EDGE, Math.max(STRIP, y));
  const home = { x: EDGE, y: EDGE };
  const base =
    place.edge === "top"
      ? home
      : { x: place.edge === "leading" ? 0 : size.w - DOCK, y: clampY(place.offset) };
  const origin = held ?? base;
  // Open or docked on the right it stays against its edge; its left follows its width.
  const right = place.edge === "trailing" && !held;
  const left = held ? held.x : right ? size.w - (menu || open ? PANEL + EDGE : width) : place.edge === "leading" && !menu && !open ? 0 : EDGE;
  const up = menu && origin.y + HEIGHT / 2 > size.h / 2;
  const room = Math.max(MENU_MIN, (up ? origin.y - EDGE : size.h - EDGE - origin.y - HEIGHT) - MENU_EDGE);

  // Near the pointer it wakes (unless the pointer only flies by); its eyes look at the pointer.
  useEffect(() => {
    const move = (event: PointerEvent) => {
      const rect = box.current?.getBoundingClientRect();
      const now = performance.now() / 1000;
      const last = pointer.current;
      pointer.current = { x: event.clientX, y: event.clientY, time: now };
      if (!rect || press.current || document.documentElement.classList.contains("locked")) return;
      const cx = rect.left + REST / 2;
      const cy = rect.top + HEIGHT / 2;
      const dx = event.clientX - cx;
      const dy = event.clientY - cy;
      const distance = Math.hypot(dx, dy);
      const speed = last ? Math.hypot(event.clientX - last.x, event.clientY - last.y) / Math.max(0.001, now - last.time) : 0;
      const fast = speed > FLING && distance > FLING_MIN;
      setAwake((was) => (distance < WAKE && (!fast || was)));
      const reach = distance < FOLLOW ? Math.min(1, distance / RAMP) : 0;
      const angle = Math.atan2(dy, dx);
      setLook({ x: Math.cos(angle) * TRAVEL * reach, y: Math.sin(angle) * TRAVEL * reach });
    };
    const leave = () => setAwake(false);
    addEventListener("pointermove", move, { passive: true });
    document.documentElement.addEventListener("pointerleave", leave);
    return () => {
      removeEventListener("pointermove", move);
      document.documentElement.removeEventListener("pointerleave", leave);
    };
  }, [REST, HEIGHT, WAKE, FOLLOW, FLING, FLING_MIN, RAMP, TRAVEL]);

  // The open menu closes with a click beside it and with Escape.
  useEffect(() => {
    if (!menu) return;
    const away = (event: PointerEvent) => {
      if (!box.current?.contains(event.target as Node)) setMenu(false);
    };
    const key = (event: KeyboardEvent) => {
      if (event.key === "Escape") setMenu(false);
    };
    addEventListener("pointerdown", away, true);
    addEventListener("keydown", key);
    return () => {
      removeEventListener("pointerdown", away, true);
      removeEventListener("keydown", key);
    };
  }, [menu]);
  useEffect(() => {
    if (menu) search.current?.focus();
    else {
      setQuery("");
      setHot(-1);
    }
  }, [menu]);

  const lines = (() => {
    const found = query.trim() ? areas.filter((area) => fold(area.title).includes(fold(query))) : areas;
    const out: ({ kind: "separator" } | { kind: "row"; label: string; hint?: string; checked?: boolean; run: () => void })[] = [];
    found.forEach((area, index) => {
      if (index && found[index - 1].group !== area.group) out.push({ kind: "separator" });
      const at = areas.indexOf(area);
      out.push({ kind: "row", label: area.title, hint: area.id === "settings" ? "⌘," : `⌘${at + 1}`, checked: area.id === current, run: () => go(area.id) });
    });
    if (query.trim()) out.push({ kind: "separator" }, { kind: "row", label: t("menu.findEverywhere", query.trim()), run: onSearch });
    else out.push({ kind: "separator" }, { kind: "row", label: t("assistant.panel.toggle"), hint: "⌘J", run: onAssistant }, { kind: "row", label: t("shell.search.go"), hint: "⌘K", run: onSearch });
    return out;
  })();
  const rows = lines.filter((line): line is Extract<typeof line, { kind: "row" }> => line.kind === "row");
  const choose = (row?: (typeof rows)[number]) => {
    if (!row) return;
    setMenu(false);
    row.run();
  };

  const settle = (center: { x: number; y: number }, velocity: { x: number; y: number }) => {
    const x = center.x - REST / 2 + velocity.x * PROJECTION;
    const y = center.y - HEIGHT / 2 + velocity.y * PROJECTION;
    const near = Math.hypot(x - EDGE, y - EDGE) < HOME;
    if (y < STRIP || near) return blobPlace.set({ edge: "top", offset: 0 });
    blobPlace.set({ edge: x + REST / 2 < size.w / 2 ? "leading" : "trailing", offset: clampY(y) });
  };

  const onDown = (event: ReactPointerEvent<HTMLDivElement>) => {
    if (event.button !== 0) return;
    const rect = box.current!.getBoundingClientRect();
    press.current = { id: event.pointerId, sx: event.clientX, sy: event.clientY, ox: rect.left, oy: rect.top, moved: false, samples: [{ x: event.clientX, y: event.clientY, time: performance.now() / 1000 }] };
    setPressing(true);
    event.currentTarget.setPointerCapture(event.pointerId);
  };
  const onMove = (event: ReactPointerEvent<HTMLDivElement>) => {
    const p = press.current;
    if (!p || p.id !== event.pointerId) return;
    const dx = event.clientX - p.sx;
    const dy = event.clientY - p.sy;
    if (!p.moved && Math.hypot(dx, dy) < THRESHOLD) return;
    if (!p.moved) {
      p.moved = true;
      setAwake(false);
      setMenu(false);
    }
    p.samples = [...p.samples, { x: event.clientX, y: event.clientY, time: performance.now() / 1000 }].slice(-SAMPLES);
    setHeld({ x: p.ox + dx, y: p.oy + dy });
    const [a, b] = p.samples.slice(-2);
    if (a && b) {
      const span = Math.max(0.001, b.time - a.time);
      const vx = (b.x - a.x) / span;
      const vy = (b.y - a.y) / span;
      setStretch({ angle: Math.atan2(vy, vx), amount: Math.min(token("--ratio-blobStretchMax"), (Math.hypot(vx, vy) / FLING) * token("--ratio-blobStretchMax") * (2 / 3)) });
    }
  };
  const onUp = (event: ReactPointerEvent<HTMLDivElement>) => {
    const p = press.current;
    if (!p || p.id !== event.pointerId) return;
    press.current = null;
    setPressing(false);
    setStretch({ angle: 0, amount: 0 });
    if (!p.moved) {
      // A second tap soon after the first is a double click (a pointer event does not count them).
      const now = performance.now();
      const double = now - tapped.current < token("--motion-duration-expand") * 2;
      tapped.current = double ? 0 : now;
      if (double) {
        // The second click of a double click: the assistant, and the menu the first one opened goes.
        setMenu(false);
        setWinking(true);
        window.setTimeout(() => setWinking(false), token("--motion-duration-expand") * 2);
        onAssistant();
      } else setMenu((was) => !was);
      return;
    }
    const first = p.samples[0];
    const last = p.samples[p.samples.length - 1];
    const span = Math.max(FRAME / 1000, last.time - first.time);
    const velocity = { x: (last.x - first.x) / span, y: (last.y - first.y) / span };
    const spot = held ?? { x: p.ox, y: p.oy };
    setHeld(null);
    settle({ x: spot.x + REST / 2, y: spot.y + HEIGHT / 2 }, velocity);
  };
  const keys = (event: ReactKeyboardEvent<HTMLElement>) => {
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      if (!menu || !rows.length) return;
      event.preventDefault();
      event.stopPropagation();
      const step = event.key === "ArrowDown" !== up ? 1 : -1;
      setHot((was) => Math.max(0, Math.min(rows.length - 1, (was < 0 ? (step > 0 ? -1 : rows.length) : was) + step)));
    } else if (event.key === "Enter" || (event.key === " " && !menu)) {
      event.preventDefault();
      event.stopPropagation();
      if (menu) choose(rows[hot] ?? rows[0]);
      else setMenu(true);
    }
  };

  const eyes = EYES[mood];
  const target = mood === "working" ? { x: 0, y: TRAVEL } : mood === "notice" ? { x: TRAVEL, y: -TRAVEL } : mood === "failed" ? { x: 0, y: TRAVEL } : look;
  const dot = !docked && !menu && (failed || news);
  const breathing = (mood === "rest" || mood === "sleep") && active && !held;
  const squeeze = pressing && !held ? token("--scale-pressButton") : 1;
  const transform = held && stretch.amount ? `rotate(${stretch.angle}rad) scale(${(1 + stretch.amount) * squeeze}, ${(1 / (1 + stretch.amount)) * squeeze}) rotate(${-stretch.angle}rad)` : undefined;

  const faceRow = (
    <div
      className="blob-face"
      role="button"
      tabIndex={0}
      aria-label={t("shell.blob.areas")}
      aria-expanded={menu}
      title={t("shell.blobFace.tooltip")}
      onPointerDown={onDown}
      onPointerMove={onMove}
      onPointerUp={onUp}
      onPointerCancel={() => {
        press.current = null;
        setPressing(false);
        setHeld(null);
        setStretch({ angle: 0, amount: 0 });
      }}
      onKeyDown={keys}
    >
      <span className="face" data-eyes={eyes} data-wink={winking || undefined}>
        {orbFace ? (
          <OrbFace mood={ORB[mood]} look={mood === "working" ? "work" : mood === "notice" ? "notice" : "ahead"} busy={mood === "working"} />
        ) : (
          <em style={{ ["--look-x" as string]: `${target.x}px`, ["--look-y" as string]: `${target.y}px` }}>
            <i />
            <i />
          </em>
        )}
      </span>
      {menu ? (
        <input
          ref={search}
          className="blob-search"
          value={query}
          placeholder={t("shell.search.go")}
          aria-label={t("menu.search")}
          spellCheck={false}
          onPointerDown={(event) => event.stopPropagation()}
          onChange={(event) => {
            setQuery(event.target.value);
            setHot(-1);
          }}
          onKeyDown={keys}
        />
      ) : (
        <span className="name" ref={label}>
          {name}
        </span>
      )}
      {dot && <b className={cx("dot", failed && "signal")} />}
    </div>
  );
  const list = menu && (
    <div className="blob-menu" role="menu" style={{ maxHeight: room }} onPointerLeave={() => setHot(-1)}>
      {lines.map((line, index) => {
        if (line.kind === "separator") return <hr key={index} />;
        const at = rows.indexOf(line);
        return (
          <button key={index} role="menuitem" className={cx(line.checked && "current", hot === at && "hot")} onPointerEnter={() => setHot(at)} onClick={() => choose(line)}>
            <span>{line.label}</span>
            {line.hint && <small>{line.hint}</small>}
            {line.checked && <Glyph icon="check" small />}
          </button>
        );
      })}
      {!rows.length && <p>{t("menu.empty")}</p>}
    </div>
  );

  return (
    <div
      ref={box}
      className={cx(
        "blob",
        `mood-${mood}`,
        (awake || open || menu) && !docked && "awake",
        docked && `docked ${place.edge}`,
        !!held && "dragging",
        busy && "syncing",
        breathing && "breathing",
        flash === "done" && "hop",
        flash === "failed" && "shake",
        menu && "menu-open",
      )}
      style={{
        left,
        width,
        ...(up ? { bottom: size.h - origin.y - HEIGHT } : { top: origin.y }),
        ...(transform ? { transform } : pressing && !held ? { scale: squeeze } : {}),
      }}
      onPointerEnter={() => setHover(true)}
      onPointerLeave={() => setHover(false)}
    >
      {up && list}
      {faceRow}
      {!up && list}
    </div>
  );
}
