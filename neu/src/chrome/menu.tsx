import { MouseEvent, useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from "react";
import { Glyph } from "./basics";

export type MenuEntry = { label: string; run?: () => void; checked?: boolean; signal?: boolean; disabled?: boolean } | "separator";

type Open = { x: number; y: number; entries: MenuEntry[] } | null;
let open: Open = null;
const listeners = new Set<() => void>();
const set = (next: Open) => { open = next; listeners.forEach(l => l()); };

export function showMenu(event: MouseEvent, entries: MenuEntry[]) {
  event.preventDefault();
  event.stopPropagation();
  if (event.type === "contextmenu") return set({ x: event.clientX, y: event.clientY, entries });
  const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
  set({ x: box.left, y: box.bottom + 4, entries });
}

export function MenuHost() {
  const menu = useSyncExternalStore(l => { listeners.add(l); return () => listeners.delete(l); }, () => open);
  const node = useRef<HTMLDivElement>(null);
  const [at, setAt] = useState({ x: 0, y: 0 });
  useLayoutEffect(() => {
    if (!menu || !node.current) return;
    const { width, height } = node.current.getBoundingClientRect();
    setAt({ x: Math.min(menu.x, innerWidth - width - 8), y: Math.min(menu.y, innerHeight - height - 8) });
  }, [menu]);
  useEffect(() => {
    const key = (e: KeyboardEvent) => e.key === "Escape" && set(null);
    addEventListener("keydown", key);
    return () => removeEventListener("keydown", key);
  }, []);
  if (!menu) return null;
  return (
    <>
      <div className="veil" onPointerDown={() => set(null)} />
      <div className="menu" ref={node} style={{ left: at.x, top: at.y }}>
        {menu.entries.map((entry, i) => entry === "separator" ? <hr key={i} /> :
          <button key={i} className={entry.signal ? "signal" : ""} disabled={entry.disabled} onClick={() => { set(null); entry.run?.(); }}>
            <span>{entry.label}</span>{entry.checked && <Glyph icon="check" small />}
          </button>)}
      </div>
    </>
  );
}
