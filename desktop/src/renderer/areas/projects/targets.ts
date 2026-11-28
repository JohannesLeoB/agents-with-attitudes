import { registerTarget } from "../../core/checkout";
import { notify } from "../../core/notices";
import { newId } from "../../core/store";
import { change, find, label, projects } from "./model";
import { t } from "../../core/texts";

registerTarget({
  id: "project",
  label: t("assistant.mention.project"),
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
    void change(project.id, { material: [...before, ...lines] }).then((kept) => {
      if (kept) notify(t("projects.amProjekt", label(project)), () => void change(project.id, { material: before }));
    });
  },
});
