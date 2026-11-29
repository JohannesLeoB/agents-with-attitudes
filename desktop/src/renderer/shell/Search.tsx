import { useState } from "react";
import { CommandMenu } from "../chrome";
import type { Listed } from "../core/area";
import { t } from "../core/texts";
import { go } from "../core/navigate";

const PER_AREA = 6;

/** One search over everything; every area answers for itself. */
export function Search({ areas, close }: { areas: Listed[]; close: () => void }) {
  const [needle, setNeedle] = useState("");
  const groups = areas.map((area) => {
    const named = needle && area.title.toLowerCase().includes(needle.toLowerCase());
    const hits = needle.trim() ? (area.search?.(needle).slice(0, PER_AREA) ?? []) : [];
    const jump = !needle || named ? [{ id: area.id, title: area.title, detail: t("shell.search.area"), icon: area.icon, open: () => {} }] : [];
    return {
      heading: needle ? area.title : undefined,
      items: [...jump, ...hits].map((hit) => ({
        id: `${area.id}:${hit.id}`,
        icon: hit.icon ?? area.icon,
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
