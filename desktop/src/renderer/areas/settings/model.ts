// The settings area's state. What the user set lives in the Swift app's database (alfa.sqlite); in a plain browser the sample world stands in.
// Both come through the bridge: loaded at start, every change written back under the key Swift uses. Only what is on screen (group, open cards, tiles)
// is kept by this app itself.
import { readPermissions, readSettings, setPermission, writeSetting, type SettingsResult } from "../../core/bridge";
import { go } from "../../core/store";
import { fail, reason, record } from "../../core/notices";
import { createStore, joinStores } from "../../core/store";
import { t } from "../../core/texts";
import pkg from "../../../../package.json";
import type { McpServer } from "../../../shared/assistant_record";
import { FORM, TODAY_DAYS, type ProjectForm } from "./form";

// The Swift setting keys the settings area reads and shows. It is a list of what the area has fields for, not a limit: the main process writes any key.
const SETTING_KEYS = [
  'settings.identity.name', 'settings.identity.role', 'settings.identity.code', 'settings.identity.phone', 'settings.identity.birthdays',
  'settings.company.name', 'settings.company.address', 'settings.company.phone', 'settings.company.web', 'settings.company.mail',
  'appearance', 'settings.startView', 'settings.lock.on', 'settings.lock.delay', 'settings.privacy.loadImages', 'settings.mail.undoSend', 'settings.gait', 'settings.export.paper', 'settings.export.turn',
  'projects.folder.scheme', 'projects.company.form',
  'projects.folder.path', 'projects.today.days',
  'assistant.face', 'assistant.role', 'assistant.tone', 'assistant.model', 'assistant.repositories', 'assistant.ask', 'assistant.mcp',
] as const

export type SettingKey = (typeof SETTING_KEYS)[number]

/** The vocabularies are Swift's: LockDelay, UndoSend, Gait, AppearanceChoice. The start view is "lastOpen" or any area. */
export const GAITS = ["playful", "sober"] as const;
export const LOCK_DELAYS = ["immediately", "minute1", "minutes5", "minutes15"] as const;
export const UNDO_SENDS = ["off", "seconds10", "seconds20", "seconds30"] as const;
/** The seconds an undo-send value stands for; "off" and anything unknown is none. */
export const undoSeconds = (value: string) => Number(value.replace("seconds", "")) || 0;

/** The permissions of the assistant, named as PrivacyCategory names them. */
const PERMISSIONS = [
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

export type FolderEntry = { id?: string; name: string; children: FolderEntry[] };
/** FolderScheme as Swift stores it. */
export type FolderScheme = {
  rootPattern: string;
  folders: FolderEntry[];
  roles: Record<string, string>;
  factsFile: string;
  leadFolder: string;
};

const COMPANY = ["name", "address", "phone", "web", "mail"] as const;

const defaults = {
  profile: { name: "", role: "", code: "", phone: "", birthdays: false },
  company: { name: "", address: "", phone: "", web: "", mail: "" },
  appearance: "system" as string,
  motion: "playful" as string,
  start: "mail" as string,
  lock: false,
  lockDelay: "immediately" as string,
  images: false,
  undoSend: "seconds10" as string,
  /** The paper exports and prints go on (an id of core/paper.ts) and how it is turned; A4 and "by content" unless chosen. */
  paper: "a4" as string,
  paperTurn: "auto" as string,
  folder: { rootPattern: "", folders: [], roles: {}, factsFile: "projekt.json", leadFolder: "_LEADS" } as FolderScheme,
  permissions: Object.fromEntries(PERMISSIONS.map((p) => [p, true])) as Record<string, boolean>,
  form: FORM as ProjectForm,
  /** How many days ahead the start page lists the tasks of the projects; the preset (project_form.json) says, none means all dated tasks. */
  todayDays: TODAY_DAYS as number | undefined,
  /** The projects folder chosen in this app: used when Swift's bookmark gives no folder. Written by the main process, shown here. */
  projectPath: "",
  /** The assistant: the company's role and tone for it (empty is neutral), the model chosen from the server's list (empty takes the default), the repositories it may work in (the app's own by default), whether changes show a card first, and the MCP servers whose tools it gets. */
  /** The face the blob shows while the assistant is open: an orb or two eyes. */
  assistantFace: "orb" as string,
  assistantRole: "",
  assistantTone: "",
  assistantModel: "",
  assistantRepositories: [pkg.repository] as string[],
  assistantAsk: false,
  assistantMcp: [] as McpServer[],
};
type Data = typeof defaults;
const DATA_KEYS = Object.keys(defaults) as (keyof Data)[];

const viewDefaults = { group: "me", open: [] as string[], tiles: { connections: true, areas: true } as Record<string, boolean> };
type View = typeof viewDefaults;

export type State = View & Data;
type Change = Partial<State> | ((state: State) => Partial<State>);

/** The desktop fields as the Swift settings keys hold them. The permissions are not here: they have their own table. */
function toKeys(d: Data): Record<SettingKey, unknown> {
  return {
    "settings.identity.name": d.profile.name,
    "settings.identity.role": d.profile.role,
    "settings.identity.code": d.profile.code,
    "settings.identity.phone": d.profile.phone,
    "settings.identity.birthdays": d.profile.birthdays,
    "settings.company.name": d.company.name,
    "settings.company.address": d.company.address,
    "settings.company.phone": d.company.phone,
    "settings.company.web": d.company.web,
    "settings.company.mail": d.company.mail,
    appearance: d.appearance,
    "settings.startView": d.start,
    "settings.lock.on": d.lock,
    "settings.lock.delay": d.lockDelay,
    "settings.privacy.loadImages": d.images,
    "settings.mail.undoSend": d.undoSend,
    "settings.export.paper": d.paper,
    "settings.export.turn": d.paperTurn,
    "settings.gait": d.motion,
    "projects.folder.scheme": d.folder,
    "projects.company.form": d.form,
    "projects.folder.path": d.projectPath,
    // Empty means none: written as null, so a cleared field stays cleared and is not read as a missing key (which takes the preset).
    "projects.today.days": d.todayDays ?? null,
    "assistant.face": d.assistantFace,
    "assistant.role": d.assistantRole,
    "assistant.tone": d.assistantTone,
    "assistant.model": d.assistantModel,
    "assistant.repositories": d.assistantRepositories,
    "assistant.ask": d.assistantAsk,
    "assistant.mcp": d.assistantMcp,
  };
}
const KEYS = [...SETTING_KEYS];

const text = (value: unknown, fallback: string) =>
  typeof value === "string" ? value : typeof value === "number" || typeof value === "boolean" ? String(value) : fallback;
const flag = (value: unknown, fallback: boolean) => (typeof value === "boolean" ? value : fallback);
/** A stored choice is kept as stored, also when this app does not know it: it is shown, and written back only when the user changes it. */
const choice = (value: unknown, fallback: string) =>
  typeof value === "string" ? value : value === undefined || value === null ? fallback : JSON.stringify(value);
const object = <T extends object>(value: unknown, fallback: T): T =>
  value && typeof value === "object" && !Array.isArray(value) ? { ...fallback, ...(value as T) } : fallback;

/** What the Swift settings say, with Swift's default wherever a key is missing or holds something else. */
function fromKeys(found: Record<string, unknown>): Data {
  const d = defaults;
  const form = object(found["projects.company.form"], d.form);
  return {
    ...d,
    profile: {
      name: text(found["settings.identity.name"], d.profile.name),
      role: text(found["settings.identity.role"], d.profile.role),
      code: text(found["settings.identity.code"], d.profile.code),
      phone: text(found["settings.identity.phone"], d.profile.phone),
      birthdays: flag(found["settings.identity.birthdays"], d.profile.birthdays),
    },
    company: Object.fromEntries(COMPANY.map((k) => [k, text(found[`settings.company.${k}`], "")])) as Data["company"],
    appearance: choice(found.appearance, d.appearance),
    start: choice(found["settings.startView"], d.start),
    lock: flag(found["settings.lock.on"], d.lock),
    lockDelay: choice(found["settings.lock.delay"], d.lockDelay),
    images: flag(found["settings.privacy.loadImages"], d.images),
    undoSend: choice(found["settings.mail.undoSend"], d.undoSend),
    paper: choice(found["settings.export.paper"], d.paper),
    paperTurn: choice(found["settings.export.turn"], d.paperTurn),
    motion: choice(found["settings.gait"], d.motion),
    folder: ((scheme) => ({ ...scheme, folders: Array.isArray(scheme.folders) ? scheme.folders : [], roles: object(scheme.roles, {}) }))(
      object(found["projects.folder.scheme"], d.folder),
    ),
    // Swift's ProjectForm.filling(from:): a stored form without its list of required fields takes the preset's.
    form: {
      ...form,
      complete: Array.isArray(form.complete) ? form.complete : d.form.complete,
      sections: (form.sections ?? []).map((section) => ({
        ...section,
        // A form stored without the field types takes them from the preset, as it does for the list of required fields.
        fields: section.fields.map((field) => ({ ...field, type: field.type ?? d.form.sections.flatMap((s) => s.fields).find((f) => f.id === field.id)?.type })),
      })),
    },
    projectPath: text(found["projects.folder.path"], d.projectPath),
    assistantFace: choice(found["assistant.face"], d.assistantFace),
    assistantRole: text(found["assistant.role"], d.assistantRole),
    assistantTone: text(found["assistant.tone"], d.assistantTone),
    assistantModel: text(found["assistant.model"], d.assistantModel),
    assistantRepositories: Array.isArray(found["assistant.repositories"]) ? (found["assistant.repositories"] as unknown[]).filter((entry): entry is string => typeof entry === "string") : d.assistantRepositories,
    assistantAsk: flag(found["assistant.ask"], d.assistantAsk),
    assistantMcp: Array.isArray(found["assistant.mcp"]) ? (found["assistant.mcp"] as McpServer[]) : d.assistantMcp,
    todayDays: ((days) => (days === null ? undefined : typeof days === "number" && Number.isFinite(days) ? days : d.todayDays))(found["projects.today.days"]),
  };
}

const view = createStore("settings", viewDefaults);
const values = createStore("settings.values", defaults, false);

const joined = joinStores(view, values, { dataKeys: DATA_KEYS, onData: (before, after) => void persist(before, after) });

const same = (a: unknown, b: unknown) => JSON.stringify(a) === JSON.stringify(b);

function refused(result: SettingsResult) {
  if (!result.error) return false;
  fail(t(result.error.key, ...result.error.args));
  return true;
}

/** Writes what changed between two states: each changed field under its Swift key, each changed permission into its column. */
async function persist(before: Data, after: Data) {
  const was = toKeys(before);
  const now = toKeys(after);
  const writes = (Object.keys(now) as SettingKey[])
    .filter((key) => !same(was[key], now[key]))
    .map((key) => writeSetting(key, now[key]));
  const grants = Object.keys(after.permissions)
    .filter((name) => before.permissions[name] !== after.permissions[name])
    .map((name) => setPermission(name, after.permissions[name]));
  try {
    const results = await Promise.all([...writes, ...grants]);
    if (results.map(refused).some(Boolean)) void loadSettings(false);
  } catch (error) {
    fail(t("settings.app.writeFailed", reason(error)));
    void loadSettings(false);
  }
}

/** Reads the settings through the bridge, at start and again after a refused write. */
export async function loadSettings(announce = true) {
  try {
    const [found, granted] = await Promise.all([readSettings(KEYS), readPermissions()]);
    values.set({ ...fromKeys(found), permissions: { ...defaults.permissions, ...granted.values } });
    if (announce && granted.missing) fail(t("settings.app.missing", granted.missing));
  } catch (error) {
    fail(t("settings.app.readFailed", reason(error)));
  }
}

/** Of two states of the data, what differs: whole values, but for the objects of single fields (profile, company, permissions) only the fields that do. */
function difference(before: Data, after: Data) {
  const old: Record<string, unknown> = {};
  const now: Record<string, unknown> = {};
  for (const key of DATA_KEYS) {
    const was = before[key];
    const is = after[key];
    if (same(was, is)) continue;
    if (key === "profile" || key === "company" || key === "permissions") {
      const names = Object.keys({ ...(was as object), ...(is as object) }).filter((name) => !same((was as Record<string, unknown>)[name], (is as Record<string, unknown>)[name]));
      old[key] = Object.fromEntries(names.map((name) => [name, (was as Record<string, unknown>)[name]]));
      now[key] = Object.fromEntries(names.map((name) => [name, (is as Record<string, unknown>)[name]]));
    } else {
      old[key] = was;
      now[key] = is;
    }
  }
  return { old, now };
}

/** A step's values laid onto the data as it is now: the objects of single fields change only those fields. */
const laid = (part: Record<string, unknown>) => (state: State): Partial<State> =>
  Object.fromEntries(
    Object.entries(part).map(([key, value]) => [key, key === "profile" || key === "company" || key === "permissions" ? { ...(state[key] as object), ...(value as object) } : value]),
  );

const dataOf = (state: State): Data => Object.fromEntries(DATA_KEYS.map((key) => [key, state[key]])) as Data;

/** The same calls as any store (get, use, set); a change to a setting is also written back.
 *  `set` files each committed change of the data as a step of the area's undo line, without a notice; `apply` changes without filing one,
 *  for a caller that files its own step. */
export const settings = {
  get: joined.get,
  use: joined.use,
  apply: (change: Change) => joined.set(change),
  set: (change: Change) => {
    const before = dataOf(joined.get());
    joined.set(change);
    const { old, now } = difference(before, dataOf(joined.get()));
    if (Object.keys(now).length)
      record({ undo: () => joined.set(laid(old)), redo: () => joined.set(laid(now)) });
  },
};

export const openSettings = (group: string, card?: string) => {
  settings.set({ group, open: card ? [card] : [] });
  go("settings");
};
