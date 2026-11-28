import world from "../shell/world.json";
import { createStore } from "../shell/store";
import { FORM } from "./form";

const permissions = ["mail", "calendar", "contacts", "drive", "projects", "todos", "time", "clickUp", "catalogEstimate", "notes", "chat", "earth"];

export const settings = createStore("settings", {
  group: "me",
  open: [] as string[],
  tiles: { connections: true, areas: true } as Record<string, boolean>,
  profile: world.settings.profile,
  company: world.settings.company,
  appearance: "system" as "system" | "light" | "dark",
  motion: "calm" as "calm" | "still",
  start: "last" as "last" | "mail" | "settings",
  lock: false,
  lockDelay: "immediately",
  images: false,
  undoSend: "10",
  folder: world.settings.folder,
  permissions: Object.fromEntries(permissions.map(p => [p, false])) as Record<string, boolean>,
  areas: ["DIY Stash", "Lager"],
  form: FORM,
});
