import { registerTarget } from "../../core/checkout";
import { toCsv } from "../../core/csv";
import { exportFile } from "../../core/files";
import { takeFromStock } from "./model";
import { t } from "../../core/texts";

const columns = (names: string[]) => [...new Set(names)];

registerTarget({ id: "take", label: t("stash.ausDemLagerEntnehmen"), run: takeFromStock });

registerTarget({
  id: "csv",
  label: t("stash.listeAlsCsv"),
  run: (pieces) => {
    const names = columns(pieces.flatMap((p) => p.values.map(([name]) => name)));
    const rows = pieces.map((p) => [
      p.title,
      p.amount,
      p.unit,
      ...names.map((name) => p.values.find(([n]) => n === name)?.[1] ?? ""),
      p.origin,
    ]);
    void exportFile(t("stash.list.fileName"), toCsv([[t("stash.list.column.title"), t("stash.export.column.quantity"), t("stash.export.column.unit"), ...names, t("stash.fact.group.origin")], ...rows]));
  },
});
