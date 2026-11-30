import { Fragment, useEffect, useState } from "react";
import { CheckRow, Mark, showMenu, SymbolButton, TextButton, TreeRow } from "../../chrome";
import { AddRow, BlockHead, BookRow, BlockNote, Buttons, Choice, FieldRow, Toggle, ValueField, ValueText } from "../../chrome";
import { RichRow } from "../../chrome";
import { connectable } from "../../core/bridge";
import { isConnected } from "../../core/connectors";
import { fileEntries, pickFiles, showFile } from "../../core/files";
import { fileSize, initials, listDate, shortDate } from "../../core/format";
import { readNumber, today } from "../../../shared/basics";
import { go } from "../../core/store";
import { newId, patch } from "../../core/store";
import { locale, money, t, tn } from "../../core/texts";
import { mail, showMessage } from "../mail/model";
import * as stashModel from "../stash/model";
import { fieldName, required, sectionName } from "../settings/form";
import { settings } from "../settings/model";
import { EstimateBlock } from "./estimate";
import * as m from "./model";
import * as service from "./services";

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
      {project.lead && (
        <Buttons>
          <TextButton accent icon="folder" onClick={() => void m.promote(project.id)}>
            {t("projects.promote")}
          </TextButton>
        </Buttons>
      )}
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

/** Links the project to a list of ClickUp or a project of Clockodo when it has none and the service is connected. */
function LinkPicker({ project, kind }: { project: m.Project; kind: "tasks" | "time" }) {
  const name = kind === "tasks" ? "clickup" : "clockodo";
  const [options, setOptions] = useState<[string, string][]>([]);
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    if (!connectable() || !isConnected(name) || service.linkOf(project.links, kind)) return;
    void (kind === "tasks" ? service.clickupLists() : service.clockodoChoices()).then((found) => {
      if ("error" in found) return setFailed(true);
      const value = found.value;
      setOptions(
        "projects" in value
          ? value.projects.map((x): [string, string] => [String(x.id), [value.customers.find((c) => c.id === x.customer)?.name, x.name].filter(Boolean).join(" · ")])
          : value.map((x): [string, string] => [x.id, [x.place, x.name].filter(Boolean).join(" · ")]),
      );
    });
  }, [project.id, project.links.length, kind, name]);
  if (!connectable() || !isConnected(name) || service.linkOf(project.links, kind)) return null;
  if (failed) return <BlockNote>{t("projects.link.failed")}</BlockNote>;
  return (
    <FieldRow label={t(kind === "tasks" ? "projects.link.chooseList" : "projects.link.chooseProject")}>
      <Choice
        value=""
        text={t(kind === "tasks" ? "projects.link.chooseList" : "projects.link.chooseProject")}
        options={options}
        label={t(kind === "tasks" ? "projects.link.chooseList" : "projects.link.chooseProject")}
        onChange={(id) => {
          const picked = options.find(([key]) => key === id);
          if (picked) void m.change(project.id, { links: service.linked(project.links, name, kind, id, picked[1]) }).then(() => m.loadServices(project.id));
        }}
      />
    </FieldRow>
  );
}

function Tasks({ project }: { project: m.Project }) {
  return (
    <>
      <LinkPicker project={project} kind="tasks" />
      {project.tasks.map((task) => (
        <CheckRow
          key={task.id}
          title={task.title}
          state={task.status}
          done={task.status === "done"}
          due={{
            value: task.due ?? "",
            label: t("projects.fallig", task.title),
            empty: !task.due,
            late: task.status !== "done" && !!task.due && task.due < today(),
            onChange: (value) => m.setTask(project.id, task.id, { due: value || undefined }),
          }}
          onToggle={() => m.moveTask(project.id, task.id, task.status === "done" ? "open" : "done")}
          removeHelp={t("projects.aufgabeEntfernen")}
          onRemove={() => m.remove(project.id, "tasks", task.id)}
        />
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
          <CheckRow
            key={stone.id}
            title={stone.title}
            diamond
            done={stone.done}
            due={{
              value: stone.date,
              label: t("stash.checkout.date", stone.title),
              onChange: (value) => set(stone.id, { date: value }),
            }}
            onToggle={() => set(stone.id, { done: !stone.done })}
            removeHelp={t("projects.meilensteinEntfernen")}
            onRemove={() => m.remove(project.id, "milestones", stone.id)}
          />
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
  const [services, setServices] = useState<[string, string][]>([]);
  const [chosen, setChosen] = useState("");
  useEffect(() => {
    if (!connectable() || !isConnected("clockodo")) return;
    void service.clockodoChoices().then((found) => {
      if ("error" in found) return;
      setServices(found.value.services.map((x): [string, string] => [String(x.id), x.name]));
      const first = found.value.services[0]?.id;
      if (first !== undefined) {
        service.chooseService(Number(service.bookingService() ?? first));
        setChosen(String(service.bookingService()));
      }
    });
  }, []);
  return (
    <>
      <LinkPicker project={project} kind="time" />
      {services.length > 0 && service.linkOf(project.links, "time") && (
        <FieldRow label={t("projects.link.service")}>
          <Choice
            value={chosen}
            options={services}
            label={t("projects.link.service")}
            onChange={(id) => {
              service.chooseService(Number(id));
              setChosen(id);
            }}
          />
        </FieldRow>
      )}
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
      <BookRow
        lead={{ value: hours, placeholder: t("projects.std"), label: t("projects.stunden"), decimal: true, onChange: setHours }}
        text={{ value: text, placeholder: t("projects.wofur"), label: t("projects.wofur"), onChange: setText }}
        action={t("projects.time.book")}
        enabled={amount > 0}
        onBook={book}
      />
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
    <TreeRow
      key={id + "/"}
      depth={depth}
      icon="folder"
      name={name}
      onOpen={() => absolute && void showFile("open", absolute)}
      onFiles={(files) => void add(files, id)}
    >
      <SymbolButton
        icon="plus"
        help={t("projects.dateiNach", name)}
        bare
        onClick={() => void pickFiles().then((files) => add(files, id))}
      />
    </TreeRow>
  );
  return (
    <div className="group">
      {folderRow("", project.name, 0)}
      {rows.map(({ entry, depth }) =>
        entry.directory ? (
          folderRow(entry.id, entry.name, depth, entry.absolute)
        ) : (
          <TreeRow
            key={entry.id}
            depth={depth}
            icon="doc"
            name={entry.name}
            note={fileSize(entry.size)}
            onOpen={() => entry.absolute && void showFile("open", entry.absolute)}
            onMenu={(e) => showMenu(e, fileEntries(entry.absolute, (ask) => void m.saveFile(entry, ask)))}
          >
            <SymbolButton icon="export" help={t("shell.file.saveDownloads")} bare onClick={() => void m.saveFile(entry)} />
            <SymbolButton icon="close" help={t("draws.menu.remove")} bare onClick={() => void m.removeFile(project.id, entry)} />
          </TreeRow>
        ),
      )}
      <AddRow prompt={t("projects.folder.new")} add={(name) => void m.addFolder(project.id, name)} />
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

/** A line of the material, read from the Stash entry it names; one the Stash does not know (yet) shows its position. */
function materialLine(line: m.MaterialLine, state: stashModel.StashState) {
  const dataset = state.datasets.find((d) => `stash/${d.id}` === line.place);
  const item = dataset?.items.find((i) => i.id === String(line.position));
  const piece = dataset && item ? stashModel.piece(dataset, item, line.amount) : undefined;
  return { title: piece?.title ?? t("projects.cart.line", line.amount, line.position, "").trim(), unit: piece?.unit ?? "", price: piece?.price, origin: dataset?.name ?? "" };
}

function Material({ project }: { project: m.Project }) {
  const state = stashModel.stash.use();
  if (!project.material.length)
    return <BlockNote>{t("projects.nochKeinMaterialIm")}</BlockNote>;
  const lines = project.material.map((line) => ({ line, ...materialLine(line, state) }));
  const sum = lines.reduce((total, { line, price }) => total + (price ?? 0) * line.amount, 0);
  return (
    <>
      {lines.map(({ line, title, unit, origin }) => (
        <FieldRow key={line.id} label={title} sub={line.part ? t("projects.partLine", t("projects.part." + line.part), origin) : origin}>
          <ValueText>
            {line.amount} {unit}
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

/** What a section of a service shows while the service is not connected: that it is not, and the way to connect it. */
function NotConnected({ service }: { service: string }) {
  const { list } = m.services.use();
  if (list.includes(service)) return null;
  return (
    <>
      <BlockNote>{t("projects.notConnected")}</BlockNote>
      <Buttons>
        <TextButton onClick={() => go("settings")}>{t("projects.connect")}</TextButton>
      </Buttons>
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
      <NotConnected service="clickup" />
      <Tasks project={project} />
      <BlockHead>{t("projects.milestones")}</BlockHead>
      <Milestones project={project} />
      <Fields project={project} />
      <Links project={project} />
      <BlockHead>{t("projects.zeiten")} {m.hours(project).toLocaleString(locale)} h</BlockHead>
      <NotConnected service="clockodo" />
      <Times project={project} />
      <BlockHead>{t("projects.section.files")}</BlockHead>
      <Files project={project} />
      <BlockHead>{t("draws.materials")}</BlockHead>
      <Material project={project} />
      <EstimateBlock projectID={project.id} />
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
