import { type CSSProperties, Fragment, useState } from "react";
import { cx, Glyph, Mark, showMenu, SymbolButton, TextButton } from "../../chrome";
import { AddRow, BlockHead, BlockNote, Buttons, Choice, FieldRow, Toggle, ValueField, ValueText } from "../../chrome";
import { RichRow } from "../../chrome";
import { fileEntries, pickFiles, showFile } from "../../core/files";
import { fileSize, initials, listDate, shortDate } from "../../core/format";
import { readNumber, today } from "../../../shared/basics";
import { go } from "../../core/store";
import { newId, patch } from "../../core/store";
import { locale, money, t, tn } from "../../core/texts";
import { mail, showMessage } from "../mail/model";
import { fieldName, required, sectionName } from "../settings/form";
import { settings } from "../settings/model";
import * as m from "./model";

/** The fields of the form that have a place of their own: a row in their section, or a block of the card. Every other field is a free value. */
const ROWS = new Set(["number", "customer", "title", "supplementTo"]);
const BLOCKS = new Set(["folders", "tasks", "time", "mail", "dates"]);
const isLink = (value: unknown): value is Record<string, string> =>
  !!value && typeof value === "object" && typeof (value as Record<string, unknown>).name === "string" && typeof (value as Record<string, unknown>).service === "string";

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
      {project.unreadable && <BlockNote>{t("projects.app.unreadableNote")}</BlockNote>}
      {project.aside && <BlockNote>{t("projects.app.setAsideNote", project.aside)}</BlockNote>}
      {gaps.length > 0 && <BlockNote>{t("projects.unvollstandig")} {names.join(", ")}</BlockNote>}
      <FieldRow label={t("projects.field.favorite")}>
        <Toggle label={t("projects.field.favorite")} on={project.favorite} onChange={(on) => m.change(project.id, { favorite: on })} />
      </FieldRow>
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
      <FieldRow label={t("projects.note")}>
        <ValueField label={t("projects.note")} value={project.note} prompt={t("projects.field.empty")} wide onChange={(v) => m.change(project.id, { note: v })} />
      </FieldRow>
    </>
  );
}

function Fields({ project }: { project: m.Project }) {
  const form = settings.use().form;
  const all = m.projects.use().list;
  const set = (id: string, value: string) => m.change(project.id, { values: { ...project.values, [id]: value } });
  const parents: [string, string][] = [["", "—"], ...all.filter((p) => p.id !== project.id).map((p): [string, string] => [p.id, [p.number, m.label(p)].filter(Boolean).join(" · ")])];
  if (project.supplementTo && !parents.some(([id]) => id === project.supplementTo)) parents.push([project.supplementTo, project.supplementTo]);
  return (
    <>
      {form.sections.map((section) => {
        const on = section.fields.filter((f) => f.on);
        const rows = on.filter((f) => ROWS.has(f.id) && f.name === undefined).map((f) => f.id);
        const free = on.filter((f) => !ROWS.has(f.id) && !BLOCKS.has(f.id));
        if (!rows.length && !free.length) return null;
        return (
          <div key={section.id} className="group">
            <BlockHead>{sectionName(section.id)}</BlockHead>
            {rows.map((key) => {
              const label = fieldName({ id: key });
              if (key === "supplementTo")
                return (
                  <FieldRow key={key} label={label}>
                    <Choice value={project.supplementTo ?? ""} options={parents} label={label} onChange={(v) => m.change(project.id, { supplementTo: v })} />
                  </FieldRow>
                );
              return (
                <Fragment key={key}>
                  {!(key === "number" && project.lead) && (
                    <FieldRow label={label}>
                      <ValueField
                        single={key !== "title"}
                        label={label}
                        value={project[key as "number" | "customer" | "title"]}
                        prompt={t("projects.field.empty")}
                        onChange={(v) => m.change(project.id, { [key]: v })}
                      />
                    </FieldRow>
                  )}
                  {key === "number" && (
                    <FieldRow label={t("projects.field.folderName")}>
                      <ValueField
                        single
                        label={t("projects.field.folderName")}
                        value={project.name}
                        prompt={t("projects.field.empty")}
                        onChange={(v) => m.change(project.id, { name: v })}
                      />
                    </FieldRow>
                  )}
                </Fragment>
              );
            })}
            {free.map((field) => (
              <FieldRow key={field.id} label={fieldName(field)}>
                <ValueField
                  label={fieldName(field)}
                  type={field.type === "date" ? "date" : "text"}
                  value={project.values[field.id] ?? ""}
                  prompt={t("projects.field.empty")}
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

/** The links to the services (ClickUp, Clockodo) as the facts file holds them: a name can be changed, a link taken away. What this area cannot read stays in the file. */
function Links({ project }: { project: m.Project }) {
  const shown = project.links.flatMap((link, index) => (isLink(link) ? [{ link, index }] : []));
  const unread = project.links.length - shown.length;
  if (!project.links.length) return null;
  const without = (index: number) => project.links.filter((_, at) => at !== index);
  return (
    <>
      <BlockHead>{t("projects.field.links")}</BlockHead>
      {shown.map(({ link, index }) => (
        <FieldRow key={index} label={link.name || link.id || link.service} sub={[link.service, link.kind].filter(Boolean).join(" · ")}>
          <ValueField
            label={t("projects.field.links")}
            value={link.name}
            prompt={t("projects.field.empty")}
            onChange={(v) => m.change(project.id, { links: project.links.map((x, at) => (at === index ? { ...link, name: v } : x)) })}
          />
          <SymbolButton
            icon="close"
            help={t("draws.menu.remove")}
            bare
            onClick={() => m.changeWithUndo(project.id, { links: without(index) }, t("projects.entfernt"))}
          />
        </FieldRow>
      ))}
      {unread > 0 && <BlockNote>{tn("projects.links.unread", unread)}</BlockNote>}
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
  const amount = readNumber(hours, { kind: "comma" }) ?? 0;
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

type Row = { entry: m.ProjectFile; depth: number };

/** The folder tree as rows: a folder, then what lies in it. Folders the disk does not list but the scheme or the paths imply are shown empty. */
function treeRows(entries: m.ProjectFile[], scheme: string[]): Row[] {
  const all = [...entries];
  const known = new Set(all.filter((e) => e.directory).map((e) => e.id));
  const imply = (path: string) => {
    const parts = path.split("/");
    for (let at = 1; at <= parts.length; at++) {
      const id = parts.slice(0, at).join("/");
      if (!known.has(id)) {
        known.add(id);
        all.push({ id, name: parts[at - 1], size: 0, type: "", folder: parts.slice(0, at - 1).join("/"), directory: true });
      }
    }
  };
  scheme.filter(Boolean).forEach(imply);
  entries.forEach((e) => e.folder && imply(e.folder));
  const walk = (path: string, depth: number): Row[] =>
    [...all.filter((e) => e.folder === path && e.directory), ...all.filter((e) => e.folder === path && !e.directory)].flatMap((entry) => [
      { entry, depth },
      ...(entry.directory ? walk(entry.id, depth + 1) : []),
    ]);
  return walk("", 1);
}

function Files({ project }: { project: m.Project }) {
  const scheme = settings.use().folder.folders.map((f) => f.name);
  const rows = treeRows(project.files, scheme);
  const add = (files: File[], folder: string) => m.addFiles(project.id, files, folder);
  const folderRow = (id: string, name: string, depth: number, absolute?: string) => (
    <div
      key={id + "/"}
      className="folder-row drop"
      style={{ "--depth": depth } as CSSProperties}
      onDragOver={(e) => {
        e.preventDefault();
        e.currentTarget.classList.add("over");
      }}
      onDragLeave={(e) => e.currentTarget.classList.remove("over")}
      onDrop={(e) => {
        e.preventDefault();
        e.currentTarget.classList.remove("over");
        void add(Array.from(e.dataTransfer.files), id);
      }}
    >
      <Glyph icon="folder" />
      <span title={name} onClick={() => absolute && void showFile("open", absolute)}>{name}</span>
      <SymbolButton
        icon="plus"
        help={t("projects.dateiNach", name)}
        bare
        onClick={() => void pickFiles().then((files) => add(files, id))}
      />
    </div>
  );
  return (
    <div className="group">
      {folderRow("", project.name, 0)}
      {rows.map(({ entry, depth }) =>
        entry.directory ? (
          folderRow(entry.id, entry.name, depth, entry.absolute)
        ) : (
          <div
            key={entry.id}
            className="folder-row file"
            style={{ "--depth": depth } as CSSProperties}
            onContextMenu={(e) => showMenu(e, fileEntries(entry.absolute, (ask) => void m.saveFile(entry, ask)))}
          >
            <Glyph icon="doc" />
            <span title={entry.name} onClick={() => entry.absolute && void showFile("open", entry.absolute)}>{entry.name}</span>
            <small>{fileSize(entry.size)}</small>
            <SymbolButton icon="export" help={t("shell.file.saveDownloads")} bare onClick={() => void m.saveFile(entry)} />
            <SymbolButton icon="close" help={t("draws.menu.remove")} bare onClick={() => m.remove(project.id, "files", entry.id)} />
          </div>
        ),
      )}
    </div>
  );
}

/** Without case, accents and the like, as ProjectTerms compares. */
const plain = (text: string) => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
const holds = (text: string, word: string) =>
  !!word && new RegExp("(?<![\\p{L}\\p{N}])" + plain(word).replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "(?![\\p{L}\\p{N}])", "u").test(plain(text));

/** ProjectTerms.pick: whole words only; what holds the number and the customer, else what holds the number, else what holds the customer. */
export function pick<T>(items: T[], text: (item: T) => string, number: string, customer: string): T[] {
  const marked = items.map((item) => ({ item, number: holds(text(item), number.trim()), customer: holds(text(item), customer.trim()) }));
  for (const found of [marked.filter((x) => x.number && x.customer), marked.filter((x) => x.number), marked.filter((x) => x.customer)])
    if (found.length) return found.map((x) => x.item);
  return [];
}

/** Mail belongs to a project when it was filed there, or (not filed anywhere) names its number and customer as whole words. */
function mailOf(project: m.Project) {
  const all = mail.get().messages;
  const loose = pick(all.filter((msg) => !msg.projectId), (msg) => `${msg.subject} ${msg.from}`, project.number, project.facts.customer || project.customer);
  return [...all.filter((msg) => msg.projectId === project.id), ...loose].sort((a, b) => b.at.localeCompare(a.at));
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
      <Links project={project} />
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
