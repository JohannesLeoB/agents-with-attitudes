import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { MenuHost } from "./chrome";
import { drawsArea } from "./areas/draws/pane";
import { mailArea } from "./areas/mail/pane";
import { projectsArea } from "./areas/projects/pane";
import { loadMail } from "./areas/mail/model";
import { loadProjects } from "./areas/projects/model";
import { loadSettings, openSettings, settings } from "./areas/settings/model";
import { settingsArea } from "./areas/settings/pane";
import { loadStash } from "./areas/stash/model";
import { stashArea } from "./areas/stash/pane";
import { reportToToday, todayArea } from "./areas/today/pane";
import "./areas/draws/targets";
import "./areas/mail/targets";
import "./areas/projects/targets";
import "./areas/stash/targets";
import { listAreas, type Listed } from "./core/area";
import { flush, hydrate } from "./core/store";
import { go, place } from "./core/navigate";
import { view, type Editor } from "./areas/draws/work";
import { undoLast } from "./core/notices";
import { Paper } from "./core/print";
import { Avatar, Blob } from "./shell/Blob";
import { Frame } from "./shell/Frame";
import { Search } from "./shell/Search";
import "@resources/tokens.css";

/** Every surface built here. Names, groups and order come from Resources/areas.json; Today is the start page. */
const AREAS: Listed[] = listAreas([todayArea], [mailArea, projectsArea, drawsArea, stashArea, settingsArea]);
reportToToday(AREAS);

const current = (id: string) => AREAS.find((a) => a.id === id) ?? AREAS[0];

function Stage({ area }: { area: Listed }) {
  return <Frame area={area.id} pane={area.usePane()} />;
}

function App() {
  const area = current(place.use().area);
  const s = settings.use();
  const [searching, setSearching] = useState(false);

  useEffect(() => {
    const root = document.documentElement;
    if (s.appearance === "system") root.removeAttribute("data-theme");
    else root.dataset.theme = s.appearance;
    root.classList.toggle("still", s.motion === "sober");
  }, [s.appearance, s.motion]);

  useEffect(() => {
    const keys = (event: KeyboardEvent) => {
      const typing = !!(event.target as HTMLElement).closest("input, textarea, select, [contenteditable=true], [contenteditable='']");
      const inMenu = !!(event.target as HTMLElement).closest(".command-menu");
      const bare = !event.metaKey && !event.ctrlKey && !event.altKey;
      if (event.key === "/" && bare && !typing) {
        event.preventDefault();
        setSearching((open) => !open);
        return;
      }
      if (event.ctrlKey && !event.metaKey && event.key.toLowerCase() === "k" && (!typing || inMenu)) {
        event.preventDefault();
        setSearching((open) => !open);
        return;
      }
      if (!event.metaKey) return;
      const target = AREAS[Number(event.key) - 1];
      if (event.key.toLowerCase() === "k") setSearching((open) => !open);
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
  .then(() => loadSettings())
  .then(() => loadProjects())
  .then(() => loadMail())
  .then(() => {
    const start = settings.get().start;
    if (start !== "lastOpen") go(start);
    // A snapshot (ALFA_AREA) names its surface in the page's hash: "<area>" or "<area>/<editor>".
    const [wanted, editor] = location.hash.slice(1).split("/");
    if (wanted) go(wanted);
    if (editor) view.set({ editor: editor as Editor });
    void loadStash();
    createRoot(document.getElementById("root")!).render(<App />);
  });
