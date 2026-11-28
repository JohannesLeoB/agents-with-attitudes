import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { MenuHost } from "./chrome/menu";
import { useMailPane } from "./mail/pane";
import { compose, openMessage } from "./mail/model";
import { settings } from "./settings/model";
import { useSettingsPane } from "./settings/pane";
import { Area, Avatar, Blob } from "./shell/Blob";
import { Frame } from "./shell/Frame";
import "./design/tokens.css";
import "./style.css";

const query = new URLSearchParams(location.search);

function first(): Area {
  const asked = query.get("area") as Area | null;
  if (asked) return asked;
  const start = settings.get().start;
  return start === "last" ? (localStorage.getItem("area") as Area | null) ?? "mail" : start;
}

if (query.get("group")) settings.set({ group: query.get("group")!, open: query.get("card") ? [query.get("card")!] : [] });
if (query.get("open")) openMessage(query.get("open")!);
if (query.get("draft")) compose({ subject: "Fensterzeile Huber", html: "Guten Tag Herr Huber,<br><br>wie besprochen schicke ich Ihnen die Planung." });

const MailArea = () => <Frame pane={useMailPane()} />;
const SettingsArea = () => <Frame pane={useSettingsPane()} />;

function App() {
  const [area, setArea] = useState<Area>(first);
  const s = settings.use();
  const go = (next: Area) => { localStorage.setItem("area", next); setArea(next); };
  useEffect(() => {
    const root = document.documentElement;
    if (s.appearance === "system") root.removeAttribute("data-theme");
    else root.dataset.theme = s.appearance;
    root.classList.toggle("still", s.motion === "still");
  }, [s.appearance, s.motion]);
  useEffect(() => {
    const key = (e: KeyboardEvent) => { if (e.metaKey && e.key === ",") { e.preventDefault(); go("settings"); } if (e.metaKey && e.key === "1") { e.preventDefault(); go("mail"); } };
    addEventListener("keydown", key);
    return () => removeEventListener("keydown", key);
  }, []);
  return (
    <div onContextMenu={e => !(e.target as HTMLElement).closest("input, [contenteditable=true], .body") && e.preventDefault()}>
      <Blob area={area} go={go} />
      <Avatar code={s.profile.code} onClick={() => { settings.set({ group: "me", open: ["profile"] }); go("settings"); }} />
      {area === "mail" ? <MailArea /> : <SettingsArea />}
      <MenuHost />
    </div>
  );
}

createRoot(document.getElementById("root")!).render(<App />);
