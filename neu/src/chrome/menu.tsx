import { type MouseEvent, useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from "react";
import { cx, Glyph } from "./basics";
import "./menu.css";

export type MenuEntry =
  | { label: string; run?: () => void; checked?: boolean; signal?: boolean; disabled?: boolean; hint?: string }
  | "separator";

type Open = { x: number; y: number; entries: MenuEntry[] } | null;
let current: Open = null;
const listeners = new Set<() => void>();

const show = (next: Open) => {
  current = next;
  listeners.forEach((listener) => listener());
};

/** Opens below the clicked control, or at the pointer for a right click. */
export function showMenu(event: MouseEvent, entries: MenuEntry[]) {
  event.preventDefault();
  event.stopPropagation();
  if (event.type === "contextmenu") return show({ x: event.clientX, y: event.clientY, entries });
  const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
  show({ x: box.left, y: box.bottom + 4, entries });
}

export function MenuHost() {
  const menu = useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      return () => void listeners.delete(listener);
    },
    () => current,
  );
  const node = useRef<HTMLDivElement>(null);
  const [at, setAt] = useState({ x: 0, y: 0 });

  useLayoutEffect(() => {
    if (!menu || !node.current) return;
    const { offsetWidth, offsetHeight } = node.current;
    setAt({
      x: Math.max(8, Math.min(menu.x, innerWidth - offsetWidth - 8)),
      y: Math.max(8, Math.min(menu.y, innerHeight - offsetHeight - 8)),
    });
    node.current.focus();
  }, [menu]);

  useEffect(() => {
    if (!menu) return;
    const key = (event: KeyboardEvent) => {
      event.stopPropagation();
      if (event.key === "Escape") return show(null);
      if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return;
      event.preventDefault();
      const buttons = [...node.current!.querySelectorAll<HTMLButtonElement>("button:not(:disabled)")];
      const step = event.key === "ArrowDown" ? 1 : -1;
      const index = buttons.indexOf(document.activeElement as HTMLButtonElement);
      buttons[(index + step + buttons.length) % buttons.length]?.focus();
    };
    addEventListener("keydown", key, true);
    return () => removeEventListener("keydown", key, true);
  }, [menu]);

  if (!menu) return null;
  return (
    <>
      <div className="veil" onPointerDown={() => show(null)} />
      <div className="menu" role="menu" tabIndex={-1} ref={node} style={{ left: at.x, top: at.y }}>
        {menu.entries.map((entry, index) =>
          entry === "separator" ? (
            <hr key={index} />
          ) : (
            <button
              key={index}
              role="menuitem"
              className={cx(entry.signal && "signal")}
              disabled={entry.disabled}
              onClick={() => {
                show(null);
                entry.run?.();
              }}
            >
              <span>{entry.label}</span>
              {entry.hint && <small>{entry.hint}</small>}
              {entry.checked && <Glyph icon="check" small />}
            </button>
          ),
        )}
      </div>
    </>
  );
}
