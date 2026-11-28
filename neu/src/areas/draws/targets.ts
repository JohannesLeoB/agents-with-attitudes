import { registerTarget } from "../../core/checkout";
import { notify } from "../../core/notices";
import { dataOf, draws, type Moodboard } from "./model";
import { patch } from "../../core/store";

registerTarget({
  id: "board",
  label: "Moodboard",
  choices: () =>
    draws
      .get()
      .works.filter((w) => w.kind === "board")
      .map((w) => ({ id: w.id, label: w.title })),
  run: (pieces, choice) => {
    const before = draws.get().works;
    const work = before.find((w) => w.id === choice);
    if (!work) return;
    const data = dataOf<Moodboard>(work);
    draws.set({
      works: patch(before, work.id, {
        variants: patch(work.variants, work.variant, { data: { ...data, tray: [...data.tray, ...pieces] } }),
      }),
    });
    notify(`In die Sammelmappe von „${work.title}“ gelegt`, () => draws.set({ works: before }));
  },
});
