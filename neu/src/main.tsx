import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { MenuHost } from "./chrome/menu";
import { drawsArea } from "./areas/draws/pane";
import { mailArea } from "./areas/mail/pane";
import { projectsArea } from "./areas/projects/pane";
import { openSettings, settings } from "./areas/settings/model";
import { settingsArea } from "./areas/settings/pane";
import { stashArea } from "./areas/stash/pane";
import { reportToToday, todayArea } from "./areas/today/pane";
import "./areas/draws/targets";
import "./areas/mail/targets";
import "./areas/projects/targets";
import "./areas/stash/targets";
import type { Area } from "./core/area";
import { flush, hydrate } from "./core/store";
import { go, place } from "./core/navigate";
import { undoLast } from "./core/notices";
import { Paper } from "./core/print";
import { Avatar, Blob } from "./shell/Blob";
import { Frame } from "./shell/Frame";
import { Search } from "./shell/Search";
import "./design/tokens.css";
import "./style.css";

/** The whole registry. A new area needs one entry here. */
const AREAS: Area[] = [todayArea, mailArea, projectsArea, drawsArea, stashArea, settingsArea];
reportToToday(AREAS);

/** Areas that want a wider right lane than the default. */
const WIDE: Record<string, number> = { projects: 360, draws: 320, stash: 320 };

const current = (id: string) => AREAS.find((a) => a.id === id) ?? mailArea;

function Stage({ area }: { area: Area }) {
  return <Frame area={area.id} pane={area.usePane()} wide={WIDE[area.id]} />;
}

function App() {
  const area = current(place.use().area);
  const s = settings.use();
  const [searching, setSearching] = useState(false);

  useEffect(() => {
    const root = document.documentElement;
    if (s.appearance === "system") root.removeAttribute("data-theme");
    else root.dataset.theme = s.appearance;
    root.classList.toggle("still", s.motion === "still");
  }, [s.appearance, s.motion]);

  useEffect(() => {
    const keys = (event: KeyboardEvent) => {
      if (!event.metaKey) return;
      const target = AREAS[Number(event.key) - 1];
      const typing = !!(event.target as HTMLElement).closest("input, textarea, [contenteditable=true]");
      if (event.key === "k") setSearching((open) => !open);
      else if (event.key === ",") go("settings");
      else if (target) go(target.id);
      else if (event.key === "z" && !event.shiftKey && !typing) {
        if (!current(place.get().area).undo?.()) undoLast();
      } else return;
      event.preventDefault();
    };
    addEventListener("keydown", keys);
    return () => removeEventListener("keydown", keys);
  }, []);

  return (
    <div
      onContextMenu={(event) => {
        if (!(event.target as HTMLElement).closest("input, textarea, [contenteditable=true], .body"))
          event.preventDefault();
      }}
    >
      <Blob areas={AREAS} current={area.id} onSearch={() => setSearching(true)} />
      <Avatar code={s.profile.code} onClick={() => openSettings("me", "profile")} />
      <Stage key={area.id} area={area} />
      {searching && <Search areas={AREAS} close={() => setSearching(false)} />}
      <MenuHost />
      <Paper />
    </div>
  );
}

// A file dropped beside a drop zone must not replace the app with the file.
for (const type of ["dragover", "drop"]) addEventListener(type, (event) => event.preventDefault());
addEventListener("pagehide", () => void flush());
document.addEventListener("visibilitychange", () => void flush());

void hydrate()
  .catch((error) => console.error("Gespeicherter Stand nicht lesbar", error))
  .then(() => {
    const start = settings.get().start;
    if (start !== "last") go(start);
    createRoot(document.getElementById("root")!).render(<App />);
  });
