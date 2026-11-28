import { showMenu, type MenuEntry } from "../chrome";
import type { Listed } from "../core/area";
import { t } from "../core/texts";
import { go } from "../core/navigate";

export function Blob({ areas, current, onSearch }: { areas: Listed[]; current: string; onSearch: () => void }) {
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
  entries.push("separator", { label: t("shell.search.go"), hint: "⌘K", run: onSearch });
  return (
    <button className="blob" title={t("shell.blob.areas")} aria-label={t("shell.blob.areas")} onClick={(event) => showMenu(event, entries)}>
      <span>
        <i />
        <i />
      </span>
    </button>
  );
}

export const Avatar = ({ code, onClick }: { code: string; onClick: () => void }) => (
  <button className="avatar" title={t("shell.avatar.profile")} aria-label={t("shell.avatar.profile")} onClick={onClick}>
    <span>{code}</span>
  </button>
);
