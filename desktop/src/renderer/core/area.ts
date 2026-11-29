// What an area is, and which areas the window lists. Names, groups and order come from Resources/areas.json (its "desktop" key lists the areas only this app has);
// code only says which surface fills an area. An area listed there without a surface here does not appear yet.
import type { ReactNode } from "react";
import directory from "@resources/areas.json";
import type { Icon, RailMark } from "../chrome";
import { t } from "./texts";

export type Side = "left" | "center" | "right";
export type LaneControl = { fold: () => void; solo: () => void; soloed: boolean };
export type { RailMark };

/** What an area puts into the three lanes. */
export type Pane = {
  names: Record<Side, string>;
  render: (side: Side, control: LaneControl) => ReactNode;
  marks: Record<Side, RailMark[]>;
};

/** A search hit; the area's icon stands for it in the command menu. */
export type Hit = { id: string; title: string; detail?: string; open: () => void };
export type TodayEntry = {
  id: string;
  title: string;
  detail?: string;
  meta?: string;
  signal?: boolean;
  open: () => void;
};

/** One entry is all it takes: menu, shortcuts, search and the start page read from it. */
export type Area = {
  id: string;
  /** Stands for the area in search and wherever areas are listed. */
  icon?: Icon;
  usePane: () => Pane;
  /** An area with its own history takes ⌘Z first; false hands it on. */
  undo?: () => boolean;
  search?: (needle: string) => Hit[];
  today?: () => TodayEntry[];
};

/** An area as the window lists it: with its name and the group it stands in. */
export type Listed = Area & { title: string; group: string };

type Entry = { id: string; titleKey: string };
type Directory = { groups: { id: string; areas: Entry[] }[]; desktop?: { areas: (Entry & { group: string; after?: string })[] } };
const { groups, desktop } = directory as Directory;
/** The areas of the file's groups, then the entries of its "desktop" key (which only this app reads) placed into their group behind the area named in `after`. */
const entries = (() => {
  const lists = new Map(groups.map((group) => [group.id, [...group.areas]]));
  for (const { group, after, ...entry } of desktop?.areas ?? []) {
    const list = lists.get(group);
    if (!list) continue;
    const at = list.findIndex((candidate) => candidate.id === after);
    list.splice(at < 0 ? list.length : at + 1, 0, entry);
  }
  return groups.flatMap((group) => lists.get(group.id)!.map((entry) => ({ ...entry, group: group.id })));
})();

let listed: Listed[] = [];

/**
 * The start areas first (in the order given, group "start"), then every area of Resources/areas.json that has a surface,
 * in the file's order and groups.
 */
export function listAreas(start: Area[], surfaces: Area[]): Listed[] {
  const first = start.map((area) => ({ ...area, title: t(`area.${area.id}`), group: "start" }));
  const rest = entries.flatMap((entry) => {
    const area = surfaces.find((candidate) => candidate.id === entry.id);
    return area ? [{ ...area, title: t(entry.titleKey), group: entry.group }] : [];
  });
  listed = [...first, ...rest];
  return listed;
}

/** The areas the window lists, for places that offer a choice of area (e.g. where to start). */
export const listedAreas = () => listed;
