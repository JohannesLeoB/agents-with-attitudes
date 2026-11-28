import { registerTarget } from "../../core/checkout";
import { toCsv } from "../../core/csv";
import { exportFile } from "../../core/files";
import { takeFromStock } from "./model";

const columns = (names: string[]) => [...new Set(names)];

registerTarget({ id: "take", label: "Aus dem Lager entnehmen", run: takeFromStock });

registerTarget({
  id: "csv",
  label: "Liste als CSV",
  run: (pieces) => {
    const names = columns(pieces.flatMap((p) => p.values.map(([name]) => name)));
    const rows = pieces.map((p) => [
      p.title,
      p.amount,
      p.unit,
      ...names.map((name) => p.values.find(([n]) => n === name)?.[1] ?? ""),
      p.origin,
    ]);
    void exportFile("Liste.csv", toCsv([["Bezeichnung", "Menge", "Einheit", ...names, "Herkunft"], ...rows]));
  },
});
