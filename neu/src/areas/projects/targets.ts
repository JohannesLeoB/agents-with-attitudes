import { registerTarget } from "../../core/checkout";
import { notify } from "../../core/notices";
import { newId } from "../../core/store";
import { change, find, label, projects } from "./model";

registerTarget({
  id: "project",
  label: "Projekt",
  choices: () =>
    projects
      .get()
      .list.filter((p) => !p.archived)
      .slice(0, 8)
      .map((p) => ({ id: p.id, label: label(p) })),
  run: (pieces, choice) => {
    const project = find(choice ?? "");
    if (!project) return;
    const before = project.material;
    const lines = pieces.map((p) => ({
      id: newId(),
      title: p.title,
      amount: p.amount,
      unit: p.unit,
      price: p.price,
      origin: p.origin,
    }));
    change(project.id, { material: [...before, ...lines] });
    notify(`Am Projekt „${label(project)}“`, () => change(project.id, { material: before }));
  },
});
