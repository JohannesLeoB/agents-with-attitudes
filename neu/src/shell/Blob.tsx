import { showMenu, type MenuEntry } from "../chrome/menu";
import type { Area } from "../core/area";
import { go } from "../core/navigate";

export function Blob({ areas, current, onSearch }: { areas: Area[]; current: string; onSearch: () => void }) {
  const entry = (area: Area, index: number): MenuEntry => ({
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
  entries.push("separator", { label: "Gehe zu …", hint: "⌘K", run: onSearch });
  return (
    <button className="blob" title="Bereiche" aria-label="Bereiche" onClick={(event) => showMenu(event, entries)}>
      <span>
        <i />
        <i />
      </span>
    </button>
  );
}

export const Avatar = ({ code, onClick }: { code: string; onClick: () => void }) => (
  <button className="avatar" title="Mein Profil" aria-label="Mein Profil" onClick={onClick}>
    <span>{code}</span>
  </button>
);
