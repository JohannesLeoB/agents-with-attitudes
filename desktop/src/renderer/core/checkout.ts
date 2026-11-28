/** Material handed from one area to another. Sources do not know the targets; areas register them. */
export type Piece = {
  id: string;
  title: string;
  amount: number;
  unit: string;
  price?: number;
  image?: string;
  values: [name: string, value: string][];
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
