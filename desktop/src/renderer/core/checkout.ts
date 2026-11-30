import type { MenuEntry } from "../chrome";
import { paperMenu } from "./paper";

/** Material handed from one area to another. Sources do not know the targets; areas register them. */
export type Piece = {
  id: string;
  title: string;
  amount: number;
  unit: string;
  price?: number;
  image?: string;
  /** What the source knows besides title, amount and price: the name and text of each value, and where it came from when the source says. */
  values: [name: string, value: string, origin?: string][];
  /** What the columns mean, by role (title, maker, group, material, color …): the first column of each role. Templates fill from these. */
  roles?: Record<string, string>;
  origin: string;
};

export type Target = {
  id: string;
  label: string;
  /** Targets that need a second choice, such as which project. */
  choices?: () => { id: string; label: string }[];
  /** What to do when there is nothing to choose from yet. */
  empty?: string;
  /** `format` is a paper format chosen for this one export; without it the Settings format is used. */
  run: (pieces: Piece[], choice?: string, format?: string) => void;
  /** The target makes a sheet of paper: its entry offers the formats on a chevron and on a right-click. */
  paper?: boolean;
};

const targets: Target[] = [];
export const registerTarget = (target: Target) => void targets.push(target);
export const checkoutTargets = () => targets;

/** Menu entries that hand the pieces to every target but `without`; a target with choices gets one entry per choice, and with none a quiet entry that says what to do. */
export const checkoutMenu = (pieces: Piece[], without: string[] = []): MenuEntry[] =>
  targets.filter((target) => !without.includes(target.id)).flatMap<MenuEntry>((target) => {
    const more = (choice?: string) => (target.paper ? { more: paperMenu((format) => target.run(pieces, choice, format)) } : {});
    if (!target.choices) return [{ label: target.label, run: () => target.run(pieces), ...more() }];
    const choices = target.choices();
    if (!choices.length) return [{ label: target.label, disabled: true, hint: target.empty }];
    return choices.map((choice) => ({ label: `${target.label}: ${choice.label}`, run: () => target.run(pieces, choice.id), ...more(choice.id) }));
  });
