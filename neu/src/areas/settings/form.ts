import defaults from "../../packs/project_form.json";
import { t } from "../../design/text";

export type Field = { id: string; on: boolean; name?: string };
export type ProjectForm = {
  phases: string[];
  kinds: string[];
  starts: string[];
  complete: string[];
  sections: { id: string; fields: Field[] }[];
};

export const FORM: ProjectForm = defaults;
const SECTIONS: Record<string, string> = {
  infos: "Infos",
  files: "Dateien",
  tasks: "Aufgaben",
  times: "Zeiten",
  money: "Geld",
  mail: "Mail und Termine",
};
export const STARTS: Record<string, string> = {
  project: "Neues Projekt",
  lead: "Neuer Lead",
  supplement: "Neuer Nachtrag",
};

export const sectionName = (id: string) => SECTIONS[id] ?? id;
export const fieldName = (f: { id: string; name?: string }) => f.name ?? t(`projects.field.${f.id}`);

export const required = (form: ProjectForm) => [
  { id: "phase", name: t("projects.phase") },
  { id: "kind", name: t("projects.kind") },
  ...form.sections
    .flatMap((s) => s.fields)
    .filter((f) => f.name !== undefined || f.id === "customer" || f.id === "title")
    .map((f) => ({ id: f.id, name: fieldName(f) })),
  ...["origin", "chance", "followUp", "focus", "budget", "offerDate", "orderDate"].map((id) => ({
    id,
    name: fieldName({ id }),
  })),
];
