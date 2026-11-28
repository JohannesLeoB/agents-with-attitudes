import { useState } from "react";
import { cx, Glyph, Mark, SymbolButton, TextButton } from "../../chrome/basics";
import { AddRow, BlockHead, BlockNote, Buttons, Choice, FieldRow, ValueField, ValueText } from "../../chrome/fields";
import { RichRow } from "../../chrome/lists";
import { dropFile, keepFile, pickFiles, saveStored } from "../../core/files";
import { fileSize, initials, listDate, shortDate } from "../../core/format";
import { go } from "../../core/navigate";
import { newId, patch } from "../../core/store";
import { t } from "../../design/text";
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
      {gaps.length > 0 && <BlockNote>Unvollständig: {names.join(", ")}</BlockNote>}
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
              aria-label={`Fällig: ${task.title}`}
              value={task.due ?? ""}
              onChange={(e) => m.setTask(project.id, task.id, { due: e.target.value || undefined })}
            />
          </div>
          <SymbolButton
            icon="close"
            help="Aufgabe entfernen"
            bare
            onClick={() => m.remove(project.id, "tasks", task.id)}
          />
        </div>
      ))}
      <AddRow prompt="Neue Aufgabe" add={(title) => m.addTask(project.id, title)} />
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
                aria-label={`Datum: ${stone.title}`}
                value={stone.date}
                onChange={(e) => set(stone.id, { date: e.target.value })}
              />
            </div>
            <SymbolButton
              icon="close"
              help="Meilenstein entfernen"
              bare
              onClick={() => m.remove(project.id, "milestones", stone.id)}
            />
          </div>
        ))}
      <AddRow
        prompt="Neuer Meilenstein"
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
        <FieldRow key={time.id} label={time.text || "Zeit"} sub={shortDate(time.date)}>
          <ValueText>{time.hours.toLocaleString("de-DE")} h</ValueText>
          <SymbolButton
            icon="close"
            help="Zeit entfernen"
            bare
            onClick={() => m.remove(project.id, "times", time.id)}
          />
        </FieldRow>
      ))}
      <div className="add-row" onKeyDown={(e) => e.key === "Enter" && book()}>
        <input
          className="hours"
          inputMode="decimal"
          placeholder="Std."
          aria-label="Stunden"
          value={hours}
          onChange={(e) => setHours(e.target.value)}
        />
        <input placeholder="Wofür" aria-label="Wofür" value={text} onChange={(e) => setText(e.target.value)} />
        <TextButton disabled={!(amount > 0)} onClick={book}>
          Buchen
        </TextButton>
      </div>
    </>
  );
}

function Files({ project }: { project: m.Project }) {
  const folders = settings.use().folder.folders.map((f) => f.name);
  const known = [...new Set([...folders, ...project.files.map((f) => f.folder)])];
  const add = async (files: File[], folder: string) => {
    const kept = await Promise.all(files.map(keepFile));
    const current = m.find(project.id);
    if (current) m.change(project.id, { files: [...current.files, ...kept.map((f) => ({ ...f, folder }))] });
    else kept.forEach((f) => void dropFile(f.id));
  };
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
            <span>{folder}</span>
            <SymbolButton
              icon="plus"
              help={`Datei nach ${folder}`}
              bare
              onClick={() => void pickFiles().then((files) => add(files, folder))}
            />
          </div>
          {project.files
            .filter((f) => f.folder === folder)
            .map((file) => (
              <div key={file.id} className="folder-row file">
                <Glyph icon="doc" />
                <span title={file.name}>{file.name}</span>
                <small>{fileSize(file.size)}</small>
                <SymbolButton icon="export" help="In „Downloads“ sichern" bare onClick={() => void saveStored(file)} />
                <SymbolButton
                  icon="close"
                  help="Entfernen"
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
    return <BlockNote>Noch kein Material. Im Stash markieren und „Checkout“ wählen.</BlockNote>;
  const sum = project.material.reduce((total, line) => total + (line.price ?? 0) * line.amount, 0);
  return (
    <>
      {project.material.map((line) => (
        <FieldRow key={line.id} label={line.title} sub={line.origin}>
          <ValueText>
            {line.amount} {line.unit}
          </ValueText>
          <SymbolButton icon="close" help="Entfernen" bare onClick={() => m.remove(project.id, "material", line.id)} />
        </FieldRow>
      ))}
      {sum > 0 && (
        <FieldRow label="Summe bekannter Preise">
          <ValueText>{sum.toLocaleString("de-DE", { style: "currency", currency: "EUR" })}</ValueText>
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
      <BlockHead>Aufgaben</BlockHead>
      <Tasks project={project} />
      <BlockHead>Meilensteine</BlockHead>
      <Milestones project={project} />
      <Fields project={project} />
      <BlockHead>Zeiten · {m.hours(project).toLocaleString("de-DE")} h</BlockHead>
      <Times project={project} />
      <BlockHead>Dateien</BlockHead>
      <Files project={project} />
      <BlockHead>Material</BlockHead>
      <Material project={project} />
      <BlockHead>Mail</BlockHead>
      {!messages.length && <BlockNote>Keine Mail zu diesem Projekt.</BlockNote>}
      {messages.slice(0, 6).map((msg) => (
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
          Nachtrag
        </TextButton>
        <TextButton icon="archive" onClick={() => m.archive(project.id)}>
          {project.archived ? "Aus dem Archiv holen" : "Archivieren"}
        </TextButton>
      </Buttons>
    </>
  );
}
