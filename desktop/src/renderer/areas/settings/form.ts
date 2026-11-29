import defaults from "@resources/project_form.json";
import { t } from "../../core/texts";

/** `type` says how a free field is typed and used: a date field is a date input and shows in the dates of the projects. */
export type Field = { id: string; on: boolean; name?: string; type?: string };
export type ProjectForm = {
  phases: string[];
  kinds: string[];
  starts: string[];
  complete: string[];
  todayDays?: number;
  sections: { id: string; fields: Field[] }[];
};

export const FORM: ProjectForm = defaults;
const SECTIONS: Record<string, string> = {
  infos: t("projects.role.infos"),
  files: t("projects.section.files"),
  tasks: t("projects.section.tasks"),
  times: t("projects.section.times"),
  money: t("projects.section.money"),
  mail: t("projects.section.mail"),
};
export const STARTS: Record<string, string> = {
  project: t("projects.start.project"),
  lead: t("projects.start.lead"),
  supplement: t("projects.start.supplement"),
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
