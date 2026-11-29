// The folder scheme tree and its edits, the same moves as Swift's FolderSchemeEngine: names stay unique among siblings,
// a folder that is renamed or moved takes the roles that point into it along.
import type { FolderEntry, FolderScheme } from "./model";

/** The roles a folder can be connected as, ProjectRole's raw values. */
export const ROLES = ["inbox", "infos", "offersOut", "offersIn", "questionnaire", "presentation", "cad", "trades", "defectPhotos"];

/** The roles every company has; the others (questionnaire, trades, ...) show once a folder has them, or when a company asks for them. */
export const COMMON_ROLES = ["inbox", "infos", "offersOut", "offersIn"];
/** The roles a scheme shows: the common ones, then every role it holds, built in or the company's own. */
export const shownRoles = (scheme: FolderScheme) => [...new Set([...COMMON_ROLES, ...Object.keys(scheme.roles)])];
/** A role renamed keeps its folder; a stored name is never rewritten by anything else. */
export const renameRole = (s: FolderScheme, role: string, name: string): FolderScheme => {
  if (!name || name === role || name in s.roles) return s;
  return { ...s, roles: Object.fromEntries(Object.entries(s.roles).map(([key, path]) => [key === role ? name : key, path])) };
};
export const removeRole = (s: FolderScheme, role: string): FolderScheme => assignRole(s, role, undefined);

type Identified = FolderEntry & { id: string };
export type Line = { folder: Identified; level: number; path: string };

const SEPARATOR = "/";
let counter = 0;
const newId = () => `${Date.now().toString(36)}${(counter++).toString(36)}${Math.random().toString(36).slice(2, 6)}`;

/** The same tree, each folder with an id; a folder stored without one gets its path as id, so the same tree always gives the same ids. */
const withIds = (folders: FolderEntry[], prefix = ""): Identified[] =>
  (Array.isArray(folders) ? folders : []).map((f) => {
    const name = String(f.name ?? "");
    const path = prefix ? prefix + SEPARATOR + name : name;
    return { ...f, id: f.id ?? `path:${path}`, name, children: withIds(f.children ?? [], path) };
  });

/** FileName.unique: the name, or the name with a number when a sibling has it. */
export function unique(name: string, siblings: FolderEntry[]) {
  const taken = new Set(siblings.map((f) => f.name));
  if (!taken.has(name)) return name;
  let n = 2;
  while (taken.has(`${name} ${n}`)) n++;
  return `${name} ${n}`;
}

function flatten(folders: Identified[], level: number, prefix: string): Line[] {
  return folders.flatMap((folder) => {
    const path = prefix ? prefix + SEPARATOR + folder.name : folder.name;
    return [{ folder, level, path }, ...flatten(folder.children as Identified[], level + 1, path)];
  });
}
export const lines = (folders: FolderEntry[]): Line[] => flatten(withIds(folders), 0, "");
export const paths = (folders: FolderEntry[]) => lines(folders).map((l) => l.path);
const pathOf = (id: string, folders: FolderEntry[]) => flatten(folders as Identified[], 0, "").find((l) => l.folder.id === id)?.path;
/** The roles whose path no folder has. */
export const dangling = (scheme: FolderScheme) => {
  const known = new Set(paths(scheme.folders));
  return Object.keys(scheme.roles).filter((r) => scheme.roles[r] && !known.has(scheme.roles[r]));
};

const adding = (folder: FolderEntry, parent: string | undefined, folders: FolderEntry[]): FolderEntry[] => {
  if (!parent) return [...folders, { ...folder, name: unique(folder.name, folders) }];
  return folders.map((item) =>
    item.id === parent
      ? { ...item, children: [...item.children, { ...folder, name: unique(folder.name, item.children) }] }
      : { ...item, children: adding(folder, parent, item.children) },
  );
};
const renaming = (id: string, name: string, folders: FolderEntry[]): FolderEntry[] =>
  folders.map((item) => ({
    ...item,
    name: item.id === id ? unique(name, folders.filter((f) => f.id !== id)) : item.name,
    children: renaming(id, name, item.children),
  }));
const removing = (id: string, folders: FolderEntry[]): FolderEntry[] =>
  folders.filter((f) => f.id !== id).map((item) => ({ ...item, children: removing(id, item.children) }));
const indenting = (id: string, folders: FolderEntry[]): FolderEntry[] => {
  const index = folders.findIndex((f) => f.id === id);
  if (index === 0) return folders;
  if (index > 0) {
    const rest = folders.filter((_, i) => i !== index);
    const moved = { ...folders[index], name: unique(folders[index].name, rest[index - 1].children) };
    return rest.map((f, i) => (i === index - 1 ? { ...f, children: [...f.children, moved] } : f));
  }
  return folders.map((item) => ({ ...item, children: indenting(id, item.children) }));
};
const outdenting = (id: string, folders: FolderEntry[]): FolderEntry[] =>
  folders.flatMap((item) => {
    const at = item.children.findIndex((c) => c.id === id);
    if (at < 0) return [{ ...item, children: outdenting(id, item.children) }];
    const moved = { ...item.children[at], name: unique(item.children[at].name, folders) };
    return [{ ...item, children: item.children.filter((_, i) => i !== at) }, moved];
  });

/** FolderSchemeEngine.following: the roles that point at `old` or below it point at `next` instead. */
const following = (roles: Record<string, string>, old: string, next: string) =>
  Object.fromEntries(
    Object.entries(roles).map(([role, path]) => [
      role,
      path === old ? next : path.startsWith(old + SEPARATOR) ? next + path.slice(old.length) : path,
    ]),
  );

/** One edit of the tree: the new scheme, with the roles following a folder whose path changed. */
function edit(scheme: FolderScheme, change: (folders: FolderEntry[]) => FolderEntry[], follow?: string): FolderScheme {
  const folders = withIds(scheme.folders);
  const old = follow ? pathOf(follow, folders) : undefined;
  const next = change(folders);
  const now = follow ? pathOf(follow, next) : undefined;
  const roles = old && now && old !== now ? following(scheme.roles, old, now) : scheme.roles;
  return { ...scheme, folders: next, roles };
}

export const addFolder = (s: FolderScheme, parent: string | undefined, name: string) =>
  edit(s, (f) => adding({ id: newId(), name, children: [] }, parent, f));
export const renameFolder = (s: FolderScheme, id: string, name: string) => edit(s, (f) => renaming(id, name, f), id);
export const removeFolder = (s: FolderScheme, id: string) => edit(s, (f) => removing(id, f));
export const indentFolder = (s: FolderScheme, id: string) => edit(s, (f) => indenting(id, f), id);
export const outdentFolder = (s: FolderScheme, id: string) => edit(s, (f) => outdenting(id, f), id);
export const assignRole = (s: FolderScheme, role: string, path?: string): FolderScheme => {
  const roles = { ...s.roles };
  if (path) roles[role] = path;
  else delete roles[role];
  return { ...s, folders: withIds(s.folders), roles };
};
