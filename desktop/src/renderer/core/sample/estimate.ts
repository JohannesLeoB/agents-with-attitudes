// The estimator in a browser: the same engine and ledger code as the main process, with the ledger kept in memory while the page lives. A browser has no company tables, so it
// estimates with the pack's numbers and says so on the card.
import pack from "@resources/estimate_pack.json";
import { answer } from "../../../shared/estimate/calls";
import { Estimator } from "../../../shared/estimate/engine";
import { Ledger } from "../../../shared/estimate/learning";
import { memoryTables } from "../../../shared/estimate/memory";
import { readPack } from "../../../shared/estimate/pack";

const ledger = new Ledger(memoryTables());
const estimator = new Estimator({
  pack: readPack(pack),
  ledger,
  company: async () => ({ state: "notSet" }),
  corpus: async () => ({ state: "notSet" }),
  referenceYear: () => new Date().getFullYear(),
});

export const call = (op: string, args?: unknown) =>
  answer(estimator, ledger, { offers: async () => ({ state: "notSet" }), refresh: () => estimator.refresh(), failure: (note) => note.key }, op, args);
