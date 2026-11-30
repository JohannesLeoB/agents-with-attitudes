import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { isCommandKey, MenuHost } from "./chrome";
import { assistantArea, ThreadOver } from "./areas/assistant/pane";
import { loadAssistant, view as assistantView } from "./areas/assistant/model";
import { drawsArea } from "./areas/draws/pane";
import { mailArea } from "./areas/mail/pane";
import { knowledgeArea } from "./areas/knowledge/pane";
import { loadKnowledge } from "./areas/knowledge/model";
import { projectsArea } from "./areas/projects/pane";
import { loadMail } from "./areas/mail/model";
import { loadProjects } from "./areas/projects/model";
import { loadConnections } from "./core/connectors";
import { loadSettings, openSettings, settings } from "./areas/settings/model";
import { settingsArea } from "./areas/settings/pane";
import { timesArea } from "./areas/times/pane";
import { loadStash } from "./areas/stash/model";
import { stashArea } from "./areas/stash/pane";
import { reportToToday, todayArea } from "./areas/today/pane";
import "./checkout";
import { listAreas, type Listed } from "./core/area";
import { flush, hydrate } from "./core/store";
import { go, place } from "./core/store";
import { view, type Editor } from "./areas/draws/work";
import { redoLast, undoLast } from "./core/notices";
import { Paper } from "./core/print";
import { Avatar, Blob, Frame, Search } from "./shell/Frame";
import "@resources/tokens.css";

/** Every surface built here. Names, groups and order come from Resources/areas.json; Today is the start page. */
const AREAS: Listed[] = listAreas([todayArea], [mailArea, assistantArea, projectsArea, timesArea, drawsArea, knowledgeArea, stashArea, settingsArea]);
reportToToday(AREAS);

const current = (id: string) => AREAS.find((a) => a.id === id) ?? AREAS[0];

function Stage({ area }: { area: Listed }) {
  return <Frame area={area.id} pane={area.usePane()} />;
}

function App() {
  const area = current(place.use().area);
  const s = settings.use();
  const [searching, setSearching] = useState(false);
  const panel = assistantView.use().panel;

  useEffect(() => {
    const root = document.documentElement;
    if (s.appearance === "system") root.removeAttribute("data-theme");
    else root.dataset.theme = s.appearance;
    root.classList.toggle("still", s.motion === "sober");
  }, [s.appearance, s.motion]);

  useEffect(() => {
    // The open command menu keeps every key to itself (⌘K and Ctrl+K close it there), so none of these act behind it.
    const keys = (event: KeyboardEvent) => {
      const typing = !!(event.target as HTMLElement).closest("input, textarea, select, [contenteditable=true], [contenteditable='']");
      const bare = !event.metaKey && !event.ctrlKey && !event.altKey;
      // ⌘K from anywhere, Ctrl+K and "/" outside a text field. "/" only opens; a held key acts once.
      const chord = isCommandKey(event) && (event.metaKey || !typing);
      if (chord || (event.key === "/" && bare && !typing)) {
        event.preventDefault();
        if (!event.repeat) setSearching((open) => (chord ? !open : true));
        return;
      }
      if (!event.metaKey) return;
      // ⌘J: the assistant over the lane of whatever area is open.
      if (event.key.toLowerCase() === "j") {
        event.preventDefault();
        assistantView.set((state) => ({ panel: !state.panel }));
        return;
      }
      const target = AREAS[Number(event.key) - 1];
      // Switching area first commits the field being typed in.
      const leave = (area: string) => {
        (document.activeElement as HTMLElement | null)?.blur();
        go(area);
      };
      if (event.key === ",") leave("settings");
      else if (target) leave(target.id);
      else if (event.key.toLowerCase() === "z" && !typing) {
        // Each area takes back its own steps: ⌘Z and ⌘⇧Z.
        const own = current(place.get().area);
        if (event.shiftKey) {
          if (!own.redo?.()) redoLast(own.id);
        } else if (!own.undo?.()) undoLast(own.id);
      } else return;
      event.preventDefault();
    };
    addEventListener("keydown", keys);
    return () => removeEventListener("keydown", keys);
  }, []);

  return (
    <div>
      <Blob areas={AREAS} current={area.id} onSearch={() => setSearching(true)} onAssistant={() => assistantView.set((state) => ({ panel: !state.panel }))} />
      <Avatar code={s.profile.code} onClick={() => openSettings("me", "profile")} />
      <Stage key={area.id} area={area} />
      {panel && area.id !== "assistant" && <ThreadOver close={() => assistantView.set({ panel: false })} />}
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
  .then(() => loadConnections())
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
    void loadKnowledge();
    void loadAssistant();
    createRoot(document.getElementById("root")!).render(<App />);
  });
