import { useState } from "react";
import { cx, Glyph, Mark, showMenu, SymbolButton, TextButton } from "../../chrome";
import { AddRow, BlockHead, BlockNote, Buttons, Choice, FieldRow, ValueField, ValueText } from "../../chrome";
import { RichRow } from "../../chrome";
import { fileEntries, pickFiles, showFile } from "../../core/files";
import { fileSize, initials, listDate, shortDate } from "../../core/format";
import { go } from "../../core/navigate";
import { newId, patch } from "../../core/store";
import { locale, money, t } from "../../core/texts";
import { mail, showMessage } from "../mail/model";
import { fieldName, required, sectionName } from "../settings/form";
import { settings } from "../settings/model";
import * as m from "./model";

const today = () => new Date().toISOString().slice(0, 10);
const OWN_FIELDS = new Set([
  "number",
  "customer",
  "title",
  "supplementTo",
  "folders",
  "tasks",
  "time",
  "mail",
  "dates",
]);
const DATES = new Set(["followUp", "offerDate", "orderDate"]);

function Head({ project }: { project: m.Project }) {
  const form = settings.use().form;
  const gaps = m.missing(project);
  const names = required(form)
    .filter((x) => gaps.includes(x.id))
    .map((x) => x.name);
  const choices = (values: string[], current: string): [string, string][] =>
    [...new Set(["", ...values, current])].map((v) => [v, v || "—"]);
  return (
    <>
      {gaps.length > 0 && <BlockNote>{t("projects.unvollstandig")} {names.join(", ")}</BlockNote>}
      <FieldRow label={t("projects.phase")}>
        <Choice
          value={project.phase}
          options={choices(form.phases, project.phase)}
          onChange={(v) => m.setPhase(project.id, v)}
        />
      </FieldRow>
      <FieldRow label={t("projects.kind")}>
        <Choice
          value={project.kind}
          options={choices(form.kinds, project.kind)}
          onChange={(v) => m.change(project.id, { kind: v })}
        />
      </FieldRow>
    </>
  );
}

function Fields({ project }: { project: m.Project }) {
  const form = settings.use().form;
  const set = (id: string, value: string) => m.change(project.id, { values: { ...project.values, [id]: value } });
  return (
    <>
      {form.sections.map((section) => {
        const on = section.fields.filter((f) => f.on);
        const free = on.filter((f) => !OWN_FIELDS.has(f.id));
        const own = section.id === "infos";
        if (!own && !free.length) return null;
        return (
          <div key={section.id} className="group">
            <BlockHead>{sectionName(section.id)}</BlockHead>
            {own &&
              (["number", "customer", "title"] as const)
                .filter((key) => on.some((f) => f.id === key))
                .map((key) => (
                  <FieldRow key={key} label={fieldName({ id: key })}>
                    <ValueField
                      single={key !== "title"}
                      label={fieldName({ id: key })}
                      value={project[key]}
                      prompt="leer"
                      onChange={(v) => m.change(project.id, { [key]: v })}
                    />
                  </FieldRow>
                ))}
            {free.map((field) => (
              <FieldRow key={field.id} label={fieldName(field)}>
                <ValueField
                  label={fieldName(field)}
                  type={DATES.has(field.id) ? "date" : "text"}
                  value={project.values[field.id] ?? ""}
                  prompt="leer"
                  onChange={(v) => set(field.id, v)}
                />
              </FieldRow>
            ))}
          </div>
        );
      })}
    </>
  );
}

function Tasks({ project }: { project: m.Project }) {
  return (
    <>
      {project.tasks.map((task) => (
        <div key={task.id} className={cx("check-row", task.status === "done" && "done")}>
          <button
            role="checkbox"
            aria-checked={task.status === "done"}
            aria-label={task.title}
            className={cx("check", task.status)}
            onClick={() => m.moveTask(project.id, task.id, task.status === "done" ? "open" : "done")}
          >
            {task.status === "done" && <Glyph icon="check" small />}
          </button>
          <div>
            <span>{task.title}</span>
            <input
              type="date"
              className={cx(
                "due",
                !task.due && "empty",
                task.status !== "done" && !!task.due && task.due < today() && "late",
              )}
              aria-label={t("projects.fallig", task.title)}
              value={task.due ?? ""}
              onChange={(e) => m.setTask(project.id, task.id, { due: e.target.value || undefined })}
            />
          </div>
          <SymbolButton
            icon="close"
            help={t("projects.aufgabeEntfernen")}
            bare
            onClick={() => m.remove(project.id, "tasks", task.id)}
          />
        </div>
      ))}
      <AddRow prompt={t("projects.neueAufgabe")} add={(title) => m.addTask(project.id, title)} />
    </>
  );
}

function Milestones({ project }: { project: m.Project }) {
  const set = (id: string, next: Partial<m.Milestone>) =>
    m.change(project.id, { milestones: patch(project.milestones, id, next) });
  return (
    <>
      {[...project.milestones]
        .sort((a, b) => a.date.localeCompare(b.date))
        .map((stone) => (
          <div key={stone.id} className={cx("check-row", stone.done && "done")}>
            <button
              role="checkbox"
              aria-checked={stone.done}
              aria-label={stone.title}
              className="check diamond"
              onClick={() => set(stone.id, { done: !stone.done })}
            >
              {stone.done && <Glyph icon="check" small />}
            </button>
            <div>
              <span>{stone.title}</span>
              <input
                type="date"
                className="due"
                aria-label={t("stash.checkout.date", stone.title)}
                value={stone.date}
                onChange={(e) => set(stone.id, { date: e.target.value })}
              />
            </div>
            <SymbolButton
              icon="close"
              help={t("projects.meilensteinEntfernen")}
              bare
              onClick={() => m.remove(project.id, "milestones", stone.id)}
            />
          </div>
        ))}
      <AddRow
        prompt={t("projects.neuerMeilenstein")}
        add={(title) =>
          m.change(project.id, {
            milestones: [...project.milestones, { id: newId(), title, date: today(), done: false }],
          })
        }
      />
    </>
  );
}

function Times({ project }: { project: m.Project }) {
  const [hours, setHours] = useState("");
  const [text, setText] = useState("");
  const amount = Number(hours.replace(",", "."));
  const book = () => {
    if (!(amount > 0)) return;
    m.change(project.id, {
      times: [...project.times, { id: newId(), date: today(), hours: amount, text: text.trim() }],
    });
    setHours("");
    setText("");
  };
  return (
    <>
      {project.times.map((time) => (
        <FieldRow key={time.id} label={time.text || t("shell.assistantCard.kind.time")} sub={shortDate(time.date)}>
          <ValueText>{time.hours.toLocaleString(locale)} h</ValueText>
          <SymbolButton
            icon="close"
            help={t("projects.zeitEntfernen")}
            bare
            onClick={() => m.remove(project.id, "times", time.id)}
          />
        </FieldRow>
      ))}
      <div className="add-row" onKeyDown={(e) => e.key === "Enter" && book()}>
        <input
          className="hours"
          inputMode="decimal"
          placeholder={t("projects.std")}
          aria-label={t("projects.stunden")}
          value={hours}
          onChange={(e) => setHours(e.target.value)}
        />
        <input placeholder={t("projects.wofur")} aria-label={t("projects.wofur")} value={text} onChange={(e) => setText(e.target.value)} />
        <TextButton disabled={!(amount > 0)} onClick={book}>
          {t("projects.time.book")}
        </TextButton>
      </div>
    </>
  );
}

function Files({ project }: { project: m.Project }) {
  const folders = settings.use().folder.folders.map((f) => f.name);
  const known = [...new Set([...folders, ...project.files.map((f) => f.folder)])];
  const add = (files: File[], folder: string) => m.addFiles(project.id, files, folder);
  return (
    <>
      {known.map((folder) => (
        <div
          key={folder}
          className="group drop"
          onDragOver={(e) => {
            e.preventDefault();
            e.currentTarget.classList.add("over");
          }}
          onDragLeave={(e) => e.currentTarget.classList.remove("over")}
          onDrop={(e) => {
            e.preventDefault();
            e.currentTarget.classList.remove("over");
            void add(Array.from(e.dataTransfer.files), folder);
          }}
        >
          <div className="folder-row">
            <Glyph icon="folder" />
            <span>{folder || project.name}</span>
            <SymbolButton
              icon="plus"
              help={t("projects.dateiNach", folder)}
              bare
              onClick={() => void pickFiles().then((files) => add(files, folder))}
            />
          </div>
          {project.files
            .filter((f) => f.folder === folder)
            .map((file) => (
              <div
                key={file.id}
                className="folder-row file"
                onContextMenu={(e) => showMenu(e, fileEntries(file.absolute, (ask) => void m.saveFile(file, ask)))}
              >
                <Glyph icon="doc" />
                <span title={file.name} onClick={() => file.absolute && void showFile("open", file.absolute)}>{file.name}</span>
                <small>{fileSize(file.size)}</small>
                <SymbolButton icon="export" help={t("shell.file.saveDownloads")} bare onClick={() => void m.saveFile(file)} />
                <SymbolButton
                  icon="close"
                  help={t("draws.menu.remove")}
                  bare
                  onClick={() => m.remove(project.id, "files", file.id)}
                />
              </div>
            ))}
        </div>
      ))}
    </>
  );
}

/** Mail belongs to a project when it was filed there, or names its number or customer. */
export function mailOf(project: m.Project) {
  const needles = [project.number, project.customer].filter((x) => x.length > 2).map((x) => x.toLowerCase());
  return mail
    .get()
    .messages.filter(
      (msg) =>
        msg.projectId === project.id ||
        (!msg.projectId && needles.some((n) => `${msg.subject} ${msg.from}`.toLowerCase().includes(n))),
    )
    .sort((a, b) => b.at.localeCompare(a.at));
}

function Material({ project }: { project: m.Project }) {
  if (!project.material.length)
    return <BlockNote>{t("projects.nochKeinMaterialIm")}</BlockNote>;
  const sum = project.material.reduce((total, line) => total + (line.price ?? 0) * line.amount, 0);
  return (
    <>
      {project.material.map((line) => (
        <FieldRow key={line.id} label={line.title} sub={line.origin}>
          <ValueText>
            {line.amount} {line.unit}
          </ValueText>
          <SymbolButton icon="close" help={t("draws.menu.remove")} bare onClick={() => m.remove(project.id, "material", line.id)} />
        </FieldRow>
      ))}
      {sum > 0 && (
        <FieldRow label={t("projects.summeBekannterPreise")}>
          <ValueText>{money(sum)}</ValueText>
        </FieldRow>
      )}
    </>
  );
}

export function ProjectCard({ project }: { project: m.Project }) {
  mail.use();
  const messages = mailOf(project);
  return (
    <>
      <Head project={project} />
      <BlockHead>{t("projects.section.tasks")}</BlockHead>
      <Tasks project={project} />
      <BlockHead>{t("projects.milestones")}</BlockHead>
      <Milestones project={project} />
      <Fields project={project} />
      <BlockHead>{t("projects.zeiten")} {m.hours(project).toLocaleString(locale)} h</BlockHead>
      <Times project={project} />
      <BlockHead>{t("projects.section.files")}</BlockHead>
      <Files project={project} />
      <BlockHead>{t("draws.materials")}</BlockHead>
      <Material project={project} />
      <BlockHead>{t("projects.field.mail")}</BlockHead>
      {!messages.length && <BlockNote>{t("projects.keineMailZuDiesem")}</BlockNote>}
      {messages.map((msg) => (
        <RichRow
          key={msg.id}
          mark={<Mark letters={initials(msg.from)} />}
          title={msg.from}
          meta={listDate(msg.at)}
          lines={[msg.subject]}
          onClick={() => {
            go("mail");
            showMessage(msg.id);
          }}
        />
      ))}
      <Buttons>
        <TextButton icon="plus" onClick={() => m.create("supplement", project)}>
          {t("projects.nachtrag")}
        </TextButton>
        <TextButton icon="archive" onClick={() => m.archive(project.id)}>
          {project.archived ? t("projects.archive.restore") : t("projects.action.archive")}
        </TextButton>
      </Buttons>
    </>
  );
}
