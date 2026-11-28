// The settings in a plain browser: the same calls as desktop/src/main/settings.ts, run on the sample world in acceptance/world,
// kept in IndexedDB. Only the bridge imports this. Values sit under the Swift app's keys, as JSON values, like the `setting` table.
import { get, set } from "idb-keyval";
import world from "@world/workshop.json";
import type { SettingsResult } from "../bridge";

type Kept = { values: Record<string, unknown>; permissions: Record<string, boolean> };

const sample = world.settings;
const seed = (): Kept => ({
  values: {
    "settings.identity.name": sample.profile.name,
    "settings.identity.role": sample.profile.role,
    "settings.identity.code": sample.profile.code,
    "settings.identity.phone": sample.profile.phone,
    "settings.identity.birthdays": sample.profile.birthdays,
    "settings.company.name": sample.company.name,
    "settings.company.address": sample.company.address,
    "settings.company.phone": sample.company.phone,
    "settings.company.web": sample.company.web,
    "settings.company.mail": sample.company.mail,
    appearance: sample.appearance,
    "settings.gait": sample.gait,
    "settings.startView": sample.startView,
    "settings.lock.on": sample.lock.on,
    "settings.lock.delay": sample.lock.delay,
    "settings.privacy.loadImages": sample.loadImages,
    "settings.mail.undoSend": sample.undoSend,
    "projects.folder.scheme": sample.folder,
  },
  permissions: {},
});

let loaded: Promise<Kept> | undefined;
const kept = () => (loaded ??= get<Kept>("settings-world").then((saved) => saved ?? seed()));

export async function read(keys: string[]): Promise<Record<string, unknown>> {
  const { values } = await kept();
  return structuredClone(Object.fromEntries(keys.filter((key) => key in values).map((key) => [key, values[key]])));
}

export async function permissions(): Promise<{ values: Record<string, boolean>; missing?: string }> {
  return { values: { ...(await kept()).permissions } };
}

const isObject = (value: unknown): value is Record<string, unknown> =>
  !!value && typeof value === "object" && !Array.isArray(value);

/** As main/settings.ts: objects are laid over the stored one field by field, so fields the area does not know stay. */
function overlay(stored: unknown, change: unknown): unknown {
  if (!isObject(stored) || !isObject(change)) return change;
  const merged: Record<string, unknown> = { ...stored };
  for (const [key, value] of Object.entries(change)) merged[key] = overlay(stored[key], value);
  return merged;
}

export async function write(key: string, value: unknown): Promise<SettingsResult> {
  const world = await kept();
  world.values[key] = structuredClone(overlay(world.values[key], value));
  await set("settings-world", world);
  return {};
}

export async function setPermission(name: string, on: boolean): Promise<SettingsResult> {
  const world = await kept();
  world.permissions[name] = on;
  await set("settings-world", world);
  return {};
}
