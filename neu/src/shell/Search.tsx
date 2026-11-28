import { useState } from "react";
import { Mark, Placeholder } from "../chrome/basics";
import { SectionHead } from "../chrome/fields";
import { RichRow } from "../chrome/lists";
import type { Area } from "../core/area";
import { go } from "../core/navigate";
import { initials } from "../core/format";

const PER_AREA = 6;

/** One search over everything; every area answers for itself. */
export function Search({ areas, close }: { areas: Area[]; close: () => void }) {
  const [needle, setNeedle] = useState("");
  const [at, setAt] = useState(0);
  const groups = areas.map((area) => {
    const named = needle && area.title.toLowerCase().includes(needle.toLowerCase());
    const hits = needle.trim() ? (area.search?.(needle).slice(0, PER_AREA) ?? []) : [];
    const jump = !needle || named ? [{ id: area.id, title: area.title, detail: "Bereich", open: () => {} }] : [];
    return { area, hits: [...jump, ...hits] };
  });
  const flat = groups.flatMap((group) => group.hits.map((hit) => ({ area: group.area, hit })));
  const choose = (index: number) => {
    const found = flat[index];
    if (!found) return;
    close();
    go(found.area.id);
    found.hit.open();
  };
  let row = -1;
  return (
    <>
      <div className="veil" onPointerDown={close} />
      <div className="search-sheet" role="dialog" aria-label="Gehe zu">
        <input
          autoFocus
          value={needle}
          placeholder="Gehe zu …"
          onChange={(event) => {
            setNeedle(event.target.value);
            setAt(0);
          }}
          onKeyDown={(event) => {
            event.stopPropagation();
            if (event.key === "Escape") close();
            if (event.key === "Enter") choose(at);
            if (event.key === "ArrowDown") setAt(Math.min(flat.length - 1, at + 1));
            if (event.key === "ArrowUp") setAt(Math.max(0, at - 1));
            if (event.key.startsWith("Arrow")) event.preventDefault();
          }}
        />
        <div className="results">
          {!flat.length && <Placeholder text="Nichts gefunden." />}
          {groups
            .filter((group) => group.hits.length)
            .map((group) => (
              <div key={group.area.id} className="group">
                {needle && <SectionHead>{group.area.title}</SectionHead>}
                {group.hits.map((hit) => {
                  const index = ++row;
                  return (
                    <RichRow
                      key={`${group.area.id}:${hit.id}`}
                      mark={<Mark letters={initials(hit.title)} />}
                      title={hit.title}
                      lines={needle && hit.detail ? [hit.detail] : []}
                      selected={index === at}
                      onClick={() => choose(index)}
                    />
                  );
                })}
              </div>
            ))}
        </div>
      </div>
    </>
  );
}
