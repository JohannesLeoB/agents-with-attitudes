import world from "../../core/world.json";
import { createStore } from "../../core/store";
import { go } from "../../core/navigate";
import { FORM } from "./form";

const permissions = [
  "mail",
  "calendar",
  "contacts",
  "drive",
  "projects",
  "todos",
  "time",
  "clickUp",
  "catalogEstimate",
  "notes",
  "chat",
  "earth",
];

export const settings = createStore("settings", {
  group: "me",
  open: [] as string[],
  tiles: { connections: true, areas: true } as Record<string, boolean>,
  profile: world.settings.profile,
  company: world.settings.company,
  appearance: "system" as "system" | "light" | "dark",
  motion: "calm" as "calm" | "still",
  start: "last" as string,
  lock: false,
  lockDelay: "immediately",
  images: false,
  undoSend: "10",
  folder: world.settings.folder,
  permissions: Object.fromEntries(permissions.map((p) => [p, false])) as Record<string, boolean>,
  form: FORM,
});

export const openSettings = (group: string, card?: string) => {
  settings.set({ group, open: card ? [card] : [] });
  go("settings");
};
