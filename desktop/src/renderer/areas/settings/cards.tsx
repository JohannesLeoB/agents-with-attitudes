import { type ReactNode, useEffect, useState } from "react";
import { SymbolButton, TextButton } from "../../chrome";
import {
  AddRow,
  BlockHead,
  BlockNote,
  Buttons,
  Choice,
  FieldRow,
  Segmented,
  Toggle,
  ValueField,
  ValueText,
} from "../../chrome";
import { projectsChooseFolder, projectsRoot } from "../../core/bridge";
import { exportFile } from "../../core/files";
import { go } from "../../core/navigate";
import { fail, notify } from "../../core/notices";
import { t } from "../../core/texts";
import { mail } from "../mail/model";
import { loadProjects, projects } from "../projects/model";
import { stash } from "../stash/model";
import { drafts } from "../draws/drafts";
import { account } from "../mail/model";
import { CONNECTORS } from "./entries";
import { ProjectForm, STARTS, fieldName, required } from "./form";
import { GAITS, LOCK_DELAYS, STARTS_VIEW, UNDO_SENDS, loadSettings, settings, undoSeconds } from "./model";

const exportAll = () =>
  exportFile(
    `alfa-daten-${new Date().toISOString().slice(0, 10)}.json`,
    JSON.stringify(
      { settings: settings.get(), mail: mail.get(), projects: projects.get(), stash: stash.get(), draws: drafts.get() },
      null,
      1,
    ),
  );

const later = () => notify(t("settings.imNeuenBauNoch"));

/** The project folder the app resolved: from the Swift app's bookmark, else the folder chosen here. It can be chosen here with the folder dialog. */
function ProjectFolder() {
  const [root, setRoot] = useState<Awaited<ReturnType<typeof projectsRoot>>>();
  const days = settings.use().todayDays;
  const read = () => void projectsRoot().then(setRoot).catch(() => setRoot({ source: "none" }));
  useEffect(read, []);
  const choose = async () => {
    const result = await projectsChooseFolder();
    if (result.error) return void fail(t(result.error.key, ...result.error.args));
    if (!result.path) return;
    await loadSettings(false);
    await loadProjects();
    read();
  };
  if (!root) return null;
  return (
    <>
      <FieldRow label={t("settings.projectFolder.mac")}>
        <ValueText>{root.path ?? t("projects.app.noRoot")}</ValueText>
        <TextButton onClick={() => void choose()}>{t("settings.projectFolder.choose")}</TextButton>
      </FieldRow>
      {root.source !== "none" && <BlockNote>{t(`settings.projectFolder.from.${root.source}`)}</BlockNote>}
      <FieldRow label={t("settings.today.days")} sub={t("settings.today.days.sub")}>
        <ValueField
          label={t("settings.today.days")}
          value={days === undefined ? "" : String(days)}
          onChange={(v) => /^-?\d+$/.test(v.trim()) && settings.set({ todayDays: Number(v.trim()) })}
        />
      </FieldRow>
    </>
  );
}

export function SettingsCard({ id }: { id: string }): ReactNode {
  const s = settings.use();
  const set = settings.set;
  const field = (scope: "profile" | "company", key: string, label: string, prompt?: string) => (
    <FieldRow label={label}>
      <ValueField
        value={String((s[scope] as Record<string, unknown>)[key] ?? "")}
        prompt={prompt}
        onChange={(v) => set({ [scope]: { ...s[scope], [key]: v } })}
      />
    </FieldRow>
  );

  if (id === "profile")
    return (
      <>
        {(["name", "role", "code", "phone"] as const).map((k) => (
          <div key={k}>{field("profile", k, t(`settings.identity.${k}`))}</div>
        ))}
        <FieldRow label={t("settings.identity.birthdays")}>
          <Toggle
            label={t("settings.identity.birthdays")}
            on={s.profile.birthdays}
            onChange={(v) => set({ profile: { ...s.profile, birthdays: v } })}
          />
        </FieldRow>
      </>
    );
  if (id === "company")
    return (
      <>
        {(["name", "address", "phone", "web", "mail"] as const).map((k) => (
          <div key={k}>
            {field("company", k, t(`settings.company.row.${k}`), t(`settings.company.row.${k}.prompt`))}
          </div>
        ))}
      </>
    );
  if (id === "appearance")
    return (
      <>
        <FieldRow label={t("settings.appearance.label")}>
          <Segmented
            value={s.appearance}
            onChange={(v) => set({ appearance: v })}
            options={[
              ["system", t("settings.appearance.system")],
              ["light", t("settings.appearance.light")],
              ["dark", t("settings.appearance.dark")],
            ]}
          />
        </FieldRow>
        <FieldRow label={t("settings.gait.label")}>
          <Segmented
            value={s.motion}
            onChange={(v) => set({ motion: v })}
            options={GAITS.map((k) => [k, t(`settings.gait.${k}`)])}
          />
        </FieldRow>
        <FieldRow label={t("settings.start.label")}>
          <Choice
            value={s.start}
            onChange={(v) => set({ start: v })}
            options={STARTS_VIEW.map((k) => [k, t(`settings.start.${k}`)])}
          />
        </FieldRow>
      </>
    );
  if (id === "lock")
    return (
      <>
        <FieldRow label={t("settings.lock.label")} sub={t("settings.imNeuenBauNoch2")}>
          <Toggle label={t("settings.lock.label")} on={s.lock} onChange={(v) => set({ lock: v })} />
        </FieldRow>
        {s.lock && (
          <FieldRow label={t("settings.lock.after")}>
            <Choice
              value={s.lockDelay}
              onChange={(v) => set({ lockDelay: v })}
              options={LOCK_DELAYS.map((k) => [
                k,
                t(`settings.lock.delay.${k}`),
              ])}
            />
          </FieldRow>
        )}
      </>
    );
  if (id === "account")
    return (
      <>
        <FieldRow label={t("settings.account.connected")}>
          <ValueText>{t("settings.integrationen")}</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.daten")}>
          <TextButton onClick={() => void exportAll()}>{t("settings.account.export")}</TextButton>
        </FieldRow>
      </>
    );
  if (id === "mailboxes")
    return (
      <>
        <BlockHead>{t("settings.mail.read")}</BlockHead>
        <FieldRow
          label={t("settings.privacy.images")}
          sub={t(s.images ? "settings.privacy.images.on" : "settings.privacy.images.off")}
        >
          <Toggle label={t("settings.privacy.images")} on={s.images} onChange={(v) => set({ images: v })} />
        </FieldRow>
        <BlockHead>{t("settings.mail.compose")}</BlockHead>
        <FieldRow label={t("settings.mail.undoSend")}>
          <Choice
            value={s.undoSend}
            onChange={(v) => set({ undoSend: v })}
            options={UNDO_SENDS.map((k) => [
              k,
              k === "off" ? t("settings.mail.undoOff") : t("settings.mail.undoSeconds", undoSeconds(k)),
            ])}
          />
        </FieldRow>
      </>
    );
  if (id === "templates") return <BlockNote>{t("settings.section.templates.detail")}</BlockNote>;
  if (id === "mailaccount")
    return (
      <>
        <FieldRow label={t("settings.account.provider")}>
          <ValueText>{t("settings.protocol.imap")}</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.account.email")}>
          <ValueText>{account().account}</ValueText>
        </FieldRow>
        <BlockNote>{t("settings.beispielpostfachEchtePostfacherSind")}</BlockNote>
      </>
    );
  if (id === "addaccount") return <BlockNote>{t("settings.dasAnschlieenEinesPostfachs")}</BlockNote>;
  if (id === "scheme")
    return (
      <>
        <BlockNote>{t("projects.folder.scheme.note")}</BlockNote>
        {(
          [
            ["rootPattern", "pattern"],
            ["factsFile", "facts"],
            ["leadFolder", "leads"],
          ] as const
        ).map(([key, name]) => (
          <FieldRow key={key} label={t(`projects.folder.${name}`)} sub={t(`projects.folder.${name}.sub`)}>
            <ValueField value={s.folder[key]} onChange={(v) => set({ folder: { ...s.folder, [key]: v } })} />
          </FieldRow>
        ))}
        <BlockHead>{t("projects.folder.tree")}</BlockHead>
        {s.folder.folders.map((f) => (
          <div key={f.name}>
            <FieldRow label={f.name} />
            {(f.children as { name: string }[]).map((c) => (
              <div key={c.name} className="indented">
                <FieldRow label={c.name} />
              </div>
            ))}
          </div>
        ))}
      </>
    );
  if (id.startsWith("area:")) return <AreaCard datasetId={id.slice(5)} />;
  if (id.startsWith("form:")) return <FormCard part={id.slice(5)} />;
  if (id === "folder") return <ProjectFolder />;
  if (id === "places")
    return (
      <>
        <BlockNote>{t("settings.places.note")}</BlockNote>
        <FieldRow label={t("settings.places.earth")}>
          <TextButton onClick={later}>{t("settings.projectFolder.choose")}</TextButton>
        </FieldRow>
      </>
    );
  if (id === "flows") return <BlockNote>{t("settings.flows.none")}</BlockNote>;
  if (id === "assistant")
    return (
      <>
        <BlockHead>{t("settings.privacy.categories")}</BlockHead>
        {Object.keys(s.permissions).map((p) => (
          <FieldRow key={p} label={t(`settings.privacy.category.${p}`)}>
            <Toggle
              label={p}
              on={s.permissions[p]}
              onChange={(v) => set({ permissions: { ...s.permissions, [p]: v } })}
            />
          </FieldRow>
        ))}
      </>
    );
  if (id === "about")
    return (
      <>
        <FieldRow label={t("settings.label.version")}>
          <ValueText>0.0.1</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.bau")}>
          <ValueText>{t("settings.build.stack")}</ValueText>
        </FieldRow>
      </>
    );
  const connector = CONNECTORS.find((c) => c.id === id);
  if (!connector) return null;
  return (
    <>
      <FieldRow label={t("settings.row.state")}>
        <ValueText>{t("settings.link.notConnected")}</ValueText>
      </FieldRow>
      <FieldRow label={t("settings.row.hosts")} sub={connector.hosts} />
      <FieldRow label={t("settings.socket.head")}>
        <ValueText>{connector.text}</ValueText>
      </FieldRow>
      <FieldRow label={t("settings.row.access")}>
        <TextButton accent onClick={later}>
          {t("settings.action.connect")}
        </TextButton>
      </FieldRow>
    </>
  );
}

function FormCard({ part }: { part: string }) {
  const form = settings.use().form;
  const change = (next: Partial<ProjectForm>) => settings.set((s) => ({ form: { ...s.form, ...next } }));
  const flip = (list: string[], id: string, on: boolean) => (on ? [...list, id] : list.filter((x) => x !== id));
  const note = <BlockNote>{t("projects.form.note")}</BlockNote>;
  const toggles = (items: { id: string; name: string }[], key: "starts" | "complete") => (
    <>
      {note}
      {items.map((x) => (
        <FieldRow key={x.id} label={x.name}>
          <Toggle
            label={x.name}
            on={form[key].includes(x.id)}
            onChange={(on) => change({ [key]: flip(form[key], x.id, on) })}
          />
        </FieldRow>
      ))}
    </>
  );

  if (part === "starts")
    return toggles(
      Object.entries(STARTS).map(([id, name]) => ({ id, name })),
      "starts",
    );
  if (part === "complete") return toggles(required(form), "complete");
  if (part === "phases" || part === "kinds")
    return (
      <>
        {note}
        {form[part].map((name) => (
          <FieldRow key={name} label={name}>
            <SymbolButton
              icon="trash"
              help={t("shell.action.remove")}
              onClick={() => {
                const before = form[part];
                change({ [part]: before.filter((x) => x !== name) });
                notify(t("shell.removed", name), () => change({ [part]: before }), {
                  redo: () => change({ [part]: before.filter((x) => x !== name) }),
                });
              }}
            />
          </FieldRow>
        ))}
        <AddRow
          prompt={t(part === "phases" ? "projects.form.newPhase" : "projects.form.newKind")}
          add={(name) => !form[part].includes(name) && change({ [part]: [...form[part], name] })}
        />
      </>
    );
  const section = form.sections.find((x) => x.id === part);
  if (!section) return null;
  const fields = (next: ProjectForm["sections"][number]["fields"]) =>
    change({ sections: form.sections.map((x) => (x.id === part ? { ...x, fields: next } : x)) });
  return (
    <>
      {note}
      {section.fields.map((f) => (
        <FieldRow key={f.id} label={fieldName(f)}>
          <Toggle
            label={fieldName(f)}
            on={f.on}
            onChange={(on) => fields(section.fields.map((x) => (x.id === f.id ? { ...x, on } : x)))}
          />
          {f.name && (
            <SymbolButton
              icon="trash"
              help={t("shell.action.remove")}
              onClick={() => fields(section.fields.filter((x) => x.id !== f.id))}
            />
          )}
        </FieldRow>
      ))}
      <AddRow
        prompt={t("projects.form.newField")}
        add={(name) => fields([...section.fields, { id: `own${Date.now()}`, name, on: true }])}
      />
    </>
  );
}

function AreaCard({ datasetId }: { datasetId: string }) {
  const dataset = stash.use().datasets.find((d) => d.id === datasetId);
  if (!dataset) return null;
  return (
    <>
      <FieldRow label={t("stash.area.name")}>
        <ValueField
          label={t("stash.area.name")}
          value={dataset.name}
          onChange={(v) =>
            v.trim() &&
            stash.set((s) => ({ datasets: s.datasets.map((d) => (d.id === datasetId ? { ...d, name: v.trim() } : d)) }))
          }
        />
      </FieldRow>
      <FieldRow label={t("settings.eintrage")}>
        <ValueText>{dataset.items.length}</ValueText>
      </FieldRow>
      <FieldRow label={t("draws.board.columns")} sub={dataset.fields.map((f) => f.name).join(", ")} />
      <Buttons>
        <TextButton
          onClick={() => {
            stash.set({ current: datasetId, group: "all", cards: [] });
            go("stash");
          }}
        >
          {t("settings.connector.usedBy.go")}
        </TextButton>
      </Buttons>
    </>
  );
}
