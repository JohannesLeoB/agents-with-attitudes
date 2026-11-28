import type { ReactNode } from "react";
import type { Icon } from "../design/icons";

export type Side = "left" | "center" | "right";
export type LaneControl = { fold: () => void; solo: () => void; soloed: boolean };
export type RailMark = { id: string; icon: Icon; help: string; on?: boolean; run: () => void };

/** What an area puts into the three lanes. */
export type Pane = {
  names: Record<Side, string>;
  render: (side: Side, control: LaneControl) => ReactNode;
  marks: Record<Side, RailMark[]>;
};

export type Hit = { id: string; title: string; detail?: string; open: () => void };
export type TodayEntry = {
  id: string;
  title: string;
  detail?: string;
  meta?: string;
  signal?: boolean;
  open: () => void;
};

/** One entry in the registry is all it takes: menu, shortcuts, search and the start page read from it. */
export type Area = {
  id: string;
  title: string;
  group: "start" | "communication" | "work" | "core";
  usePane: () => Pane;
  /** An area with its own history takes ⌘Z first; false hands it on. */
  undo?: () => boolean;
  search?: (needle: string) => Hit[];
  today?: () => TodayEntry[];
};
