import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { isCommandKey, LockScreen, MenuHost } from "./chrome";
import { assistantArea, ThreadOver } from "./areas/assistant/pane";
import { loadAssistant, view as assistantView } from "./areas/assistant/model";
import { drawsArea } from "./areas/draws/pane";
import { mailArea } from "./areas/mail/pane";
import { knowledgeArea } from "./areas/knowledge/pane";
import { loadKnowledge } from "./areas/knowledge/model";
import { projectsArea } from "./areas/projects/pane";
import { folderViews, loadMail, mail } from "./areas/mail/model";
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
import { onShellCommand, tellShell } from "./core/bridge";
import * as locking from "./core/lock";
import { fail } from "./core/notices";
import { t } from "./core/texts";
import { Paper } from "./core/print";
import { Avatar, Frame, Search } from "./shell/Frame";
import { Blob } from "./shell/blob";
import "@resources/tokens.css";

/** Every surface built here. Names, groups and order come from Resources/areas.json; Today is the start page. */
const AREAS: Listed[] = listAreas([todayArea], [mailArea, assistantArea, projectsArea, timesArea, drawsArea, knowledgeArea, stashArea, settingsArea]);
reportToToday(AREAS);

const current = (id: string) => AREAS.find((a) => a.id === id) ?? AREAS[0];

function Stage({ area }: { area: Listed }) {
  return <Frame area={area.id} pane={area.usePane()} />;
}

/** The unread mails of every inbox: what the Dock icon shows. */
const unreadMail = () =>
  mail
    .get()
    .accounts.flatMap((account) => folderViews(account.id).filter((folder) => folder.role === "inbox"))
    .reduce((sum, folder) => sum + folder.unseen, 0);

/** The key or the menu names something to do; both can reach the page, so the same command twice in a breath acts once. */
let lastCommand = { key: "", at: 0 };
type Command = "search" | "assistant" | "undo" | "redo" | "lock" | "area";
const once = (command: Command, value = "") => {
  const key = command + value;
  const now = Date.now();
  const again = lastCommand.key === key && now - lastCommand.at < 80;
  lastCommand = { key, at: now };
  return !again;
};

const typingIn = (target: EventTarget | null) =>
  !!(target as HTMLElement | null)?.closest?.("input, textarea, select, [contenteditable=true], [contenteditable='']");

/** The lock screen over the window, or alone before anything is loaded. */
function LockView({ initials, name }: { initials: string; name: string }) {
  const phase = locking.lock.use();
  const asking = phase.phase === "password" || phase.phase === "passwordWrong";
  const wrong = phase.wait > 0 ? t("shell.lock.passwordWait", phase.wait) : t("shell.lock.passwordWrong");
  return (
    <LockScreen
      initials={initials}
      name={name}
      asking={asking}
      touch={phase.touchID}
      waiting={phase.phase === "touchID"}
      error={phase.phase === "touchIDFailed" ? t("shell.lock.touchFailed") : phase.phase === "passwordWrong" ? wrong : undefined}
      labels={{
        touch: t("shell.lock.touch"),
        touchWaiting: t("shell.lock.touchWaiting"),
        password: t("shell.lock.usePassword"),
        unlock: t("shell.lock.unlock"),
        useTouch: t("shell.lock.useTouch"),
        prompt: t("shell.lock.passcode.enter"),
      }}
      onTouch={() => void locking.useTouch()}
      onAsk={phase.passcode ? locking.usePassword : undefined}
      onSubmit={(code) => void locking.submit(code)}
      onBack={locking.backToTouch}
    />
  );
}

function App() {
  const area = current(place.use().area);
  const s = settings.use();
  const [searching, setSearching] = useState(false);
  const panel = assistantView.use().panel;
  const phase = locking.lock.use();
  const shut = phase.phase !== "open";
  const unread = (mail.use(), unreadMail());

  useEffect(() => {
    const root = document.documentElement;
    if (s.appearance === "system") root.removeAttribute("data-theme");
    else root.dataset.theme = s.appearance;
    root.classList.toggle("still", s.motion === "sober");
  }, [s.appearance, s.motion]);

  // The lock follows its settings.
  useEffect(() => locking.configure({ on: s.lock, delay: s.lockDelay }), [s.lock, s.lockDelay]);
  // The Mac's menu bar lists the areas; the Dock icon counts the unread mails.
  useEffect(() => tellShell({ areas: AREAS.map((a) => ({ id: a.id, title: a.title })) }), []);
  useEffect(() => tellShell({ unread }), [unread]);

  useEffect(() => {
    // Switching area first commits the field being typed in.
    const leave = (area: string) => {
      (document.activeElement as HTMLElement | null)?.blur();
      go(area);
    };
    // Each area takes back its own steps: ⌘Z and ⌘⇧Z. In a text field the field takes its own steps first.
    const step = (redo: boolean, typing: boolean) => {
      if (typing) return void document.execCommand(redo ? "redo" : "undo");
      const own = current(place.get().area);
      if (redo) {
        if (!own.redo?.()) redoLast(own.id);
      } else if (!own.undo?.()) undoLast(own.id);
    };
    // The menu bar's commands.
    const stop = onShellCommand((name, value) => {
      if (locking.shut() || !once(name as Command, value)) return;
      if (name === "search") setSearching((open) => !open);
      else if (name === "assistant") assistantView.set((state) => ({ panel: !state.panel }));
      else if (name === "area" && value) leave(value);
      else if (name === "undo" || name === "redo") step(name === "redo", typingIn(document.activeElement));
      else if (name === "lock") locking.lockNow();
    });
    // The open command menu keeps every key to itself (⌘K and Ctrl+K close it there), so none of these act behind it.
    const keys = (event: KeyboardEvent) => {
      locking.touch();
      // Under the lock no key reaches the window behind it.
      if (locking.shut()) return;
      const typing = typingIn(event.target);
      const bare = !event.metaKey && !event.ctrlKey && !event.altKey;
      // ⌘K from anywhere, Ctrl+K and "/" outside a text field. "/" only opens; a held key acts once.
      const chord = isCommandKey(event) && (event.metaKey || !typing);
      if (chord || (event.key === "/" && bare && !typing)) {
        event.preventDefault();
        if (!event.repeat && once("search")) setSearching((open) => (chord ? !open : true));
        return;
      }
      if (!event.metaKey) return;
      // ⌘J: the assistant over the lane of whatever area is open.
      if (event.key.toLowerCase() === "j") {
        event.preventDefault();
        if (once("assistant")) assistantView.set((state) => ({ panel: !state.panel }));
        return;
      }
      const target = AREAS[Number(event.key) - 1];
      if (event.key === ",") leave("settings");
      else if (target) leave(target.id);
      else if (event.key.toLowerCase() === "z" && !typing) {
        if (once(event.shiftKey ? "redo" : "undo")) step(event.shiftKey, false);
      } else if (event.key.toLowerCase() === "l" && event.shiftKey) {
        if (once("lock")) locking.lockNow();
      } else return;
      event.preventDefault();
    };
    addEventListener("keydown", keys);
    // Every input of the person starts the idle time again; leaving the app and coming back are the lock's business too.
    const input = () => locking.touch();
    const inputs = ["pointerdown", "pointermove", "wheel", "touchstart"] as const;
    for (const type of inputs) addEventListener(type, input, { capture: true, passive: true });
    addEventListener("blur", locking.resign);
    addEventListener("focus", locking.arrive);
    return () => {
      stop?.();
      removeEventListener("keydown", keys);
      for (const type of inputs) removeEventListener(type, input, { capture: true });
      removeEventListener("blur", locking.resign);
      removeEventListener("focus", locking.arrive);
    };
  }, []);

  return (
    <div className={shut ? "locked" : undefined}>
      <Blob areas={AREAS} current={area.id} onSearch={() => setSearching(true)} onAssistant={() => assistantView.set((state) => ({ panel: !state.panel }))} />
      <Avatar code={s.profile.code} onClick={() => openSettings("me", "profile")} />
      <Stage key={area.id} area={area} />
      {panel && area.id !== "assistant" && <ThreadOver close={() => assistantView.set({ panel: false })} />}
      {searching && <Search areas={AREAS} close={() => setSearching(false)} />}
      <MenuHost />
      <Paper />
      {shut && <LockView initials={s.profile.code} name={s.profile.name} />}
    </div>
  );
}

// A file dropped beside a drop zone must not replace the app with the file.
for (const type of ["dragover", "drop"]) addEventListener(type, (event) => event.preventDefault());
addEventListener("pagehide", () => void flush());
document.addEventListener("visibilitychange", () => void flush());

const root = createRoot(document.getElementById("root")!);
const failures: string[] = [];
/** A load that fails is told after the window is up; it does not stop the others or the window. */
const guarded = (what: string, load: () => Promise<unknown>) => () =>
  load().catch((error) => void failures.push(t("shell.start.failed", what, error instanceof Error ? error.message : String(error))));

/** Nothing of the user's is read before the main process lets it: while it holds the app locked, only the lock screen shows. */
async function unlockFirst() {
  await locking.launch();
  if (!locking.shut()) return;
  root.render(<LockView initials="" name="" />);
  await new Promise<void>((resolve) => {
    const watch = () => (locking.shut() ? void setTimeout(watch, 200) : resolve());
    watch();
  });
}

void hydrate()
  .catch((error) => failures.push(t("shell.start.failed", "state", String(error))))
  .then(() => unlockFirst())
  .then(guarded("settings", loadSettings))
  .then(guarded("connections", loadConnections))
  .then(guarded("projects", loadProjects))
  .then(guarded("mail", loadMail))
  .then(() => {
    // The lock follows its settings from here.
    const { lock, lockDelay } = settings.get();
    locking.configure({ on: lock, delay: lockDelay });
  })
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
    root.render(<App />);
    failures.forEach((text) => fail(text));
  });
