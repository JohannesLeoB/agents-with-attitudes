import type { MenuEntry } from "../chrome";

/** Material handed from one area to another. Sources do not know the targets; areas register them. */
export type Piece = {
  id: string;
  title: string;
  amount: number;
  unit: string;
  price?: number;
  image?: string;
  values: [name: string, value: string][];
  /** What the columns mean, by role (title, maker, group, material, color …): the first column of each role. Templates fill from these. */
  roles?: Record<string, string>;
  origin: string;
};

export type Target = {
  id: string;
  label: string;
  /** Targets that need a second choice, such as which project. */
  choices?: () => { id: string; label: string }[];
  run: (pieces: Piece[], choice?: string) => void;
};

const targets: Target[] = [];
export const registerTarget = (target: Target) => void targets.push(target);
export const checkoutTargets = () => targets;

/** Menu entries that hand the pieces to every target; a target with choices gets one entry per choice. */
export const checkoutMenu = (pieces: Piece[]): MenuEntry[] =>
  targets.flatMap<MenuEntry>((target) =>
    target.choices
      ? target.choices().map((choice) => ({ label: `${target.label}: ${choice.label}`, run: () => target.run(pieces, choice.id) }))
      : [{ label: target.label, run: () => target.run(pieces) }],
  );
